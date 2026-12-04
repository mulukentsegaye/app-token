package com.tokenguard.token_guard

import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch

class TrackerRuntimeCoordinator private constructor(context: Context) {

    companion object {
        @Volatile
        private var instance: TrackerRuntimeCoordinator? = null

        fun getInstance(context: Context): TrackerRuntimeCoordinator {
            return instance ?: synchronized(this) {
                instance ?: TrackerRuntimeCoordinator(context.applicationContext)
                    .also { instance = it }
            }
        }
    }

    private val appContext = context.applicationContext
    private val dbHelper = TokenGuardDbHelper.getInstance(appContext)
    private val configStore = TrackerConfigStore(appContext)
    private val notificationHelper = NotificationHelper(appContext)
    private val mainHandler = Handler(Looper.getMainLooper())
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)

    private val stateLock = Any()

    @Volatile
    private var eventSink: EventChannel.EventSink? = null

    private var trackedApps: Map<String, TrackedAppConfig> = emptyMap()
    private var settings: TrackerSettings = TrackerSettings()

    private var activeApp: TrackedAppConfig? = null
    private var sessionStartMillis: Long = 0L
    private var currentLocalDateKey: String = ""
    private var dailyBaseSeconds: Int = 0
    private var weeklyBaseSeconds: Int = 0
    private val pendingUnflushedSeconds = mutableMapOf<String, Int>()
    private var lastSnapshot: LiveSessionSnapshot = LiveSessionSnapshot()
    private var tickJob: Job? = null
    private var isScreenLocked: Boolean = false

    init {
        reloadConfigsLocked()
    }

    fun setEventSink(sink: EventChannel.EventSink?) {
        eventSink = sink
        if (sink != null) {
            emitEvent("stateChanged", currentSnapshot())
        }
    }

    fun currentSnapshot(): LiveSessionSnapshot {
        synchronized(stateLock) {
            return lastSnapshot
        }
    }

    fun syncFromFlutter(apps: List<TrackedAppConfig>, newSettings: TrackerSettings) {
        configStore.saveFromFlutter(apps, newSettings)
        synchronized(stateLock) {
            trackedApps = apps.associateBy { it.packageName }
            settings = newSettings

            val current = activeApp
            if (current != null) {
                val updated = trackedApps[current.packageName]
                if (updated == null || !updated.isActive) {
                    stopActiveSessionLocked(emitSessionCompleted = true)
                } else {
                    activeApp = updated
                    refreshBasesFromDbLocked(updated.packageName)
                    updateTickSnapshotAndNotificationLocked(System.currentTimeMillis(), emitTick = true)
                }
            }
        }
    }

    fun onServiceConnected() {
        synchronized(stateLock) {
            reloadConfigsLocked()
        }
    }

    fun onForegroundPackageChanged(packageName: String) {
        synchronized(stateLock) {
            if (isScreenLocked) {
                return
            }

            if (trackedApps.isEmpty()) {
                reloadConfigsLocked()
            }

            val current = activeApp
            if (current != null && current.packageName == packageName) {
                // Already actively tracking this app.
                return
            }

            // Leaving previous tracked app (either to another tracked app or non-tracked/home).
            if (current != null) {
                stopActiveSessionLocked(emitSessionCompleted = true)
            }

            val target = trackedApps[packageName]
            if (target != null && target.isActive) {
                startSessionLocked(target)
            }
        }
    }

    fun onScreenOff() {
        synchronized(stateLock) {
            isScreenLocked = true
            if (activeApp != null) {
                stopActiveSessionLocked(emitSessionCompleted = true)
            } else {
                notificationHelper.cancelLiveNotification()
            }
        }
    }

    fun onUserPresent() {
        synchronized(stateLock) {
            isScreenLocked = false
        }
    }

    fun onServiceStopped() {
        synchronized(stateLock) {
            stopActiveSessionLocked(emitSessionCompleted = true)
        }
    }

    private fun reloadConfigsLocked() {
        trackedApps = configStore.loadTrackedApps()
        settings = configStore.loadSettings()
    }

    private fun startSessionLocked(app: TrackedAppConfig) {
        val nowMillis = System.currentTimeMillis()
        activeApp = app
        sessionStartMillis = nowMillis
        currentLocalDateKey = DateWeekHelper.toLocalDateKey(nowMillis)
        refreshBasesFromDbLocked(app.packageName)

        updateTickSnapshotAndNotificationLocked(nowMillis, emitTick = true)

        tickJob?.cancel()
        tickJob = scope.launch {
            while (isActive) {
                delay(1000L)
                synchronized(stateLock) {
                    val runningApp = activeApp ?: return@launch
                    val tickNow = System.currentTimeMillis()
                    val tickDateKey = DateWeekHelper.toLocalDateKey(tickNow)

                    // Handle live local midnight rollover cleanly while app remains foregrounded.
                    if (tickDateKey != currentLocalDateKey) {
                        val segmentStart = sessionStartMillis
                        sessionStartMillis = tickNow
                        currentLocalDateKey = tickDateKey
                        dbHelper.insertCompletedSession(
                            runningApp.packageName,
                            segmentStart,
                            tickNow,
                        )
                        refreshBasesFromDbLocked(runningApp.packageName)
                        emitEvent("sessionCompleted", lastSnapshot)
                    }

                    updateTickSnapshotAndNotificationLocked(tickNow, emitTick = true)
                }
            }
        }
    }

    private fun stopActiveSessionLocked(emitSessionCompleted: Boolean) {
        tickJob?.cancel()
        tickJob = null

        val finishedApp = activeApp
        val startMillis = sessionStartMillis
        val endMillis = System.currentTimeMillis()

        activeApp = null
        sessionStartMillis = 0L
        currentLocalDateKey = ""
        dailyBaseSeconds = 0
        weeklyBaseSeconds = 0
        lastSnapshot = LiveSessionSnapshot(isTracking = false)

        // Vanish live notification immediately on exit/screen-off.
        notificationHelper.cancelLiveNotification()

        if (finishedApp != null && startMillis > 0L && endMillis > startMillis) {
            val durationSeconds = ((endMillis - startMillis) / 1000L).toInt()
            if (durationSeconds >= 1) {
                val pkg = finishedApp.packageName
                pendingUnflushedSeconds[pkg] = (pendingUnflushedSeconds[pkg] ?: 0) + durationSeconds
                scope.launch(Dispatchers.IO) {
                    runCatching {
                        dbHelper.insertCompletedSession(
                            packageName = pkg,
                            startMillis = startMillis,
                            endMillis = endMillis,
                        )
                    }
                    synchronized(stateLock) {
                        val remainingPending = (pendingUnflushedSeconds[pkg] ?: 0) - durationSeconds
                        if (remainingPending > 0) {
                            pendingUnflushedSeconds[pkg] = remainingPending
                        } else {
                            pendingUnflushedSeconds.remove(pkg)
                        }
                    }
                    if (emitSessionCompleted) {
                        emitEvent("sessionCompleted", currentSnapshot())
                    }
                }
                return
            }
        }

        if (emitSessionCompleted) {
            emitEvent("stateChanged", LiveSessionSnapshot(isTracking = false))
        }
    }

    private fun refreshBasesFromDbLocked(packageName: String) {
        val nowMillis = System.currentTimeMillis()
        val todayKey = DateWeekHelper.toLocalDateKey(nowMillis)
        val (weekStartKey, weekEndKey) = DateWeekHelper.weekDateRangeKeys(
            nowMillis = nowMillis,
            weekStartDay = settings.weekStartDay,
        )
        val pending = pendingUnflushedSeconds[packageName] ?: 0
        dailyBaseSeconds = dbHelper.getDailyUsedSeconds(packageName, todayKey) + pending
        weeklyBaseSeconds = dbHelper.getRangeUsedSeconds(packageName, weekStartKey, weekEndKey) + pending
    }

    private fun updateTickSnapshotAndNotificationLocked(nowMillis: Long, emitTick: Boolean) {
        val app = activeApp ?: return
        val sessionSeconds = ((nowMillis - sessionStartMillis) / 1000L).toInt().coerceAtLeast(0)
        val totalDailyUsed = dailyBaseSeconds + sessionSeconds
        val totalWeeklyUsed = weeklyBaseSeconds + sessionSeconds

        val snapshot = LiveSessionSnapshot(
            isTracking = true,
            packageName = app.packageName,
            appName = app.appName,
            sessionSeconds = sessionSeconds,
            dailyBaseSeconds = dailyBaseSeconds,
            weeklyBaseSeconds = weeklyBaseSeconds,
            dailyLimitSeconds = app.dailyLimitSeconds,
            weeklyLimitSeconds = app.weeklyLimitSeconds,
        )
        lastSnapshot = snapshot

        notificationHelper.postOrUpdateLiveNotification(
            appName = app.appName,
            sessionSeconds = sessionSeconds,
            dailyUsedSeconds = totalDailyUsed,
            dailyLimitSeconds = app.dailyLimitSeconds,
            weeklyUsedSeconds = totalWeeklyUsed,
            weeklyLimitSeconds = app.weeklyLimitSeconds,
            showRemaining = settings.showRemaining,
        )

        checkAndFireAlertsLocked(
            app = app,
            nowMillis = nowMillis,
            totalDailyUsed = totalDailyUsed,
            totalWeeklyUsed = totalWeeklyUsed,
        )

        if (emitTick) {
            emitEvent("tick", snapshot)
        }
    }

    private fun checkAndFireAlertsLocked(
        app: TrackedAppConfig,
        nowMillis: Long,
        totalDailyUsed: Int,
        totalWeeklyUsed: Int,
    ) {
        if (!settings.alertsEnabled) return

        val todayKey = DateWeekHelper.toLocalDateKey(nowMillis)
        val (weekStartKey, _) = DateWeekHelper.weekDateRangeKeys(nowMillis, settings.weekStartDay)

        val dailyPct = DurationFormatHelper.usedPercent(totalDailyUsed, app.dailyLimitSeconds)
        val weeklyPct = DurationFormatHelper.usedPercent(totalWeeklyUsed, app.weeklyLimitSeconds)

        val warnPct = settings.warningThresholdPercent
        val depletedPct = settings.depletedThresholdPercent

        if (dailyPct >= depletedPct) {
            val key = "${app.packageName}_daily_${depletedPct}_$todayKey"
            if (!configStore.hasAlertFired(key)) {
                configStore.markAlertFired(key)
                notificationHelper.postThresholdAlert(
                    packageName = app.packageName,
                    appName = app.appName,
                    periodLabel = "daily",
                    thresholdPercent = depletedPct,
                    remainingSeconds = 0,
                )
            }
        } else if (dailyPct >= warnPct) {
            val key = "${app.packageName}_daily_${warnPct}_$todayKey"
            if (!configStore.hasAlertFired(key)) {
                configStore.markAlertFired(key)
                notificationHelper.postThresholdAlert(
                    packageName = app.packageName,
                    appName = app.appName,
                    periodLabel = "daily",
                    thresholdPercent = warnPct,
                    remainingSeconds = (app.dailyLimitSeconds - totalDailyUsed).coerceAtLeast(0),
                )
            }
        }

        if (weeklyPct >= depletedPct) {
            val key = "${app.packageName}_weekly_${depletedPct}_$weekStartKey"
            if (!configStore.hasAlertFired(key)) {
                configStore.markAlertFired(key)
                notificationHelper.postThresholdAlert(
                    packageName = app.packageName,
                    appName = app.appName,
                    periodLabel = "weekly",
                    thresholdPercent = depletedPct,
                    remainingSeconds = 0,
                )
            }
        } else if (weeklyPct >= warnPct) {
            val key = "${app.packageName}_weekly_${warnPct}_$weekStartKey"
            if (!configStore.hasAlertFired(key)) {
                configStore.markAlertFired(key)
                notificationHelper.postThresholdAlert(
                    packageName = app.packageName,
                    appName = app.appName,
                    periodLabel = "weekly",
                    thresholdPercent = warnPct,
                    remainingSeconds = (app.weeklyLimitSeconds - totalWeeklyUsed).coerceAtLeast(0),
                )
            }
        }
    }

    private fun emitEvent(eventType: String, snapshot: LiveSessionSnapshot) {
        val sink = eventSink ?: return
        val payload = snapshot.toEventMap(eventType)
        mainHandler.post {
            runCatching { sink.success(payload) }
        }
    }
}
