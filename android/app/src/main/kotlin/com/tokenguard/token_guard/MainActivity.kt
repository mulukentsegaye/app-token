package com.tokenguard.token_guard

import android.Manifest
import android.accessibilityservice.AccessibilityServiceInfo
import android.app.Activity
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import android.view.accessibility.AccessibilityManager
import androidx.core.app.ActivityCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.nio.charset.StandardCharsets

class MainActivity : FlutterActivity() {

    companion object {
        private const val METHOD_CHANNEL = "com.tokenguard.token_guard/tracker"
        private const val EVENT_CHANNEL = "com.tokenguard.token_guard/tracker_events"
        private const val REQ_POST_NOTIFICATIONS = 5101
        private const val REQ_EXPORT_BACKUP = 5102
        private const val REQ_IMPORT_BACKUP = 5103
    }

    private val activityScope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private lateinit var coordinator: TrackerRuntimeCoordinator
    private lateinit var notificationHelper: NotificationHelper
    private lateinit var installedAppsProvider: InstalledAppsProvider

    private var pendingNotificationResult: MethodChannel.Result? = null
    private var pendingExportResult: MethodChannel.Result? = null
    private var pendingExportContent: String? = null
    private var pendingImportResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        coordinator = TrackerRuntimeCoordinator.getInstance(applicationContext)
        notificationHelper = NotificationHelper(applicationContext)
        installedAppsProvider = InstalledAppsProvider(applicationContext)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInstalledApps" -> {
                        activityScope.launch {
                            try {
                                val apps = installedAppsProvider.getLaunchableApps()
                                result.success(apps)
                            } catch (e: Exception) {
                                result.error("INSTALLED_APPS_ERROR", e.message, null)
                            }
                        }
                    }

                    "getPermissionStatus" -> {
                        result.success(buildPermissionStatusMap())
                    }

                    "requestNotificationPermission" -> {
                        handleRequestNotificationPermission(result)
                    }

                    "openAccessibilitySettings" -> {
                        val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success(null)
                    }

                    "openNotificationSettings" -> {
                        val intent = Intent().apply {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                action = Settings.ACTION_APP_NOTIFICATION_SETTINGS
                                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                            } else {
                                action = Settings.ACTION_APPLICATION_DETAILS_SETTINGS
                                data = Uri.parse("package:$packageName")
                            }
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success(null)
                    }

                    "requestBatteryOptimizationExemption" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                            if (!pm.isIgnoringBatteryOptimizations(packageName)) {
                                val intent = Intent(
                                    Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                                    Uri.parse("package:$packageName"),
                                )
                                runCatching { startActivity(intent) }
                                    .onFailure {
                                        startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                                    }
                            }
                        }
                        result.success(null)
                    }

                    "syncNativeConfig" -> {
                        val rawApps = call.argument<List<Map<String, Any?>>>("trackedApps").orEmpty()
                        val rawSettings = call.argument<Map<String, Any?>>("settings").orEmpty()

                        val apps = rawApps.mapNotNull { item ->
                            val pkg = item["packageName"] as? String ?: return@mapNotNull null
                            TrackedAppConfig(
                                packageName = pkg,
                                appName = item["appName"] as? String ?: pkg,
                                dailyLimitSeconds = (item["dailyLimitSeconds"] as? Number)?.toInt() ?: 3600,
                                weeklyLimitSeconds = (item["weeklyLimitSeconds"] as? Number)?.toInt() ?: 25200,
                                isActive = item["isActive"] as? Boolean ?: true,
                            )
                        }
                        val settings = TrackerSettings(
                            weekStartDay = rawSettings["weekStartDay"] as? String ?: "monday",
                            showRemaining = rawSettings["showRemaining"] as? Boolean ?: false,
                            warningThresholdPercent = (rawSettings["warningThresholdPercent"] as? Number)?.toInt() ?: 80,
                            depletedThresholdPercent = (rawSettings["depletedThresholdPercent"] as? Number)?.toInt() ?: 100,
                            alertsEnabled = rawSettings["alertsEnabled"] as? Boolean ?: true,
                        )
                        coordinator.syncFromFlutter(apps, settings)
                        result.success(null)
                    }

                    "getLiveTrackingState" -> {
                        result.success(coordinator.currentSnapshot().toEventMap("snapshot"))
                    }

                    "exportBackupJson" -> {
                        val fileName = call.argument<String>("fileName") ?: "tokenguard_backup.json"
                        val content = call.argument<String>("jsonContent")
                        if (content == null) {
                            result.error("INVALID_ARGS", "Missing jsonContent", null)
                            return@setMethodCallHandler
                        }
                        pendingExportResult?.error("CANCELLED", "Superseded by new export", null)
                        pendingExportResult = result
                        pendingExportContent = content

                        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "application/json"
                            putExtra(Intent.EXTRA_TITLE, fileName)
                        }
                        @Suppress("DEPRECATION")
                        startActivityForResult(intent, REQ_EXPORT_BACKUP)
                    }

                    "importBackupJson" -> {
                        pendingImportResult?.error("CANCELLED", "Superseded by new import", null)
                        pendingImportResult = result

                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "*/*"
                            putExtra(
                                Intent.EXTRA_MIME_TYPES,
                                arrayOf("application/json", "text/plain", "application/octet-stream"),
                            )
                        }
                        @Suppress("DEPRECATION")
                        startActivityForResult(intent, REQ_IMPORT_BACKUP)
                    }

                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(
                object : EventChannel.StreamHandler {
                    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                        coordinator.setEventSink(events)
                    }

                    override fun onCancel(arguments: Any?) {
                        coordinator.setEventSink(null)
                    }
                },
            )
    }

    private fun buildPermissionStatusMap(): Map<String, Any> {
        val powerManager = getSystemService(Context.POWER_SERVICE) as? PowerManager
        val batteryExempt = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && powerManager != null) {
            powerManager.isIgnoringBatteryOptimizations(packageName)
        } else {
            true
        }

        return mapOf(
            "notificationsGranted" to notificationHelper.hasNotificationPermission(),
            "accessibilityEnabled" to isAccessibilityServiceEnabled(),
            "batteryOptimizationExempt" to batteryExempt,
            "androidSdkInt" to Build.VERSION.SDK_INT,
        )
    }

    private fun isAccessibilityServiceEnabled(): Boolean {
        if (AppMonitorAccessibilityService.isServiceRunning) return true

        val am = getSystemService(Context.ACCESSIBILITY_SERVICE) as? AccessibilityManager
        val expectedComponent = ComponentName(this, AppMonitorAccessibilityService::class.java)
        if (am != null) {
            val enabledServices = am.getEnabledAccessibilityServiceList(
                AccessibilityServiceInfo.FEEDBACK_ALL_MASK,
            )
            if (enabledServices.any {
                    it.resolveInfo?.serviceInfo?.let { info ->
                        info.packageName == expectedComponent.packageName &&
                            info.name == expectedComponent.className
                    } == true
                }
            ) {
                return true
            }
        }

        val enabledRaw = Settings.Secure.getString(
            contentResolver,
            Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES,
        ) ?: return false

        val flat = expectedComponent.flattenToString()
        val shortFlat = expectedComponent.flattenToShortString()
        return enabledRaw.split(':').any {
            it.equals(flat, ignoreCase = true) || it.equals(shortFlat, ignoreCase = true)
        }
    }

    private fun handleRequestNotificationPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            if (notificationHelper.hasNotificationPermission()) {
                result.success(true)
                return
            }
            pendingNotificationResult?.success(false)
            pendingNotificationResult = result
            ActivityCompat.requestPermissions(
                this,
                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                REQ_POST_NOTIFICATIONS,
            )
        } else {
            result.success(notificationHelper.hasNotificationPermission())
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_POST_NOTIFICATIONS) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingNotificationResult?.success(granted || notificationHelper.hasNotificationPermission())
            pendingNotificationResult = null
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)

        when (requestCode) {
            REQ_EXPORT_BACKUP -> {
                val result = pendingExportResult
                val content = pendingExportContent
                pendingExportResult = null
                pendingExportContent = null
                if (result == null) return

                val uri = data?.data
                if (resultCode != Activity.RESULT_OK || uri == null || content == null) {
                    result.success(false)
                    return
                }
                activityScope.launch {
                    val outcome = withContext(Dispatchers.IO) {
                        runCatching {
                            contentResolver.openOutputStream(uri)?.use { stream ->
                                stream.write(content.toByteArray(StandardCharsets.UTF_8))
                                stream.flush()
                            } ?: error("Unable to open output stream")
                        }
                    }
                    outcome.fold(
                        onSuccess = { result.success(true) },
                        onFailure = { result.error("EXPORT_FAILED", it.message, null) },
                    )
                }
            }

            REQ_IMPORT_BACKUP -> {
                val result = pendingImportResult
                pendingImportResult = null
                if (result == null) return

                val uri = data?.data
                if (resultCode != Activity.RESULT_OK || uri == null) {
                    result.success(null)
                    return
                }
                activityScope.launch {
                    val outcome = withContext(Dispatchers.IO) {
                        runCatching {
                            contentResolver.openInputStream(uri)?.use { stream ->
                                stream.bufferedReader(StandardCharsets.UTF_8).readText()
                            } ?: error("Unable to open input stream")
                        }
                    }
                    outcome.fold(
                        onSuccess = { result.success(it) },
                        onFailure = { result.error("IMPORT_FAILED", it.message, null) },
                    )
                }
            }
        }
    }

    override fun onDestroy() {
        activityScope.cancel()
        super.onDestroy()
    }
}
