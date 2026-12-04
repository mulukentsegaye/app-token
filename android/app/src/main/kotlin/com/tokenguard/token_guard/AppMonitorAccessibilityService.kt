package com.tokenguard.token_guard

import android.accessibilityservice.AccessibilityService
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.view.accessibility.AccessibilityEvent
import android.view.inputmethod.InputMethodManager
import androidx.core.content.ContextCompat

class AppMonitorAccessibilityService : AccessibilityService() {

    companion object {
        @Volatile
        var isServiceRunning: Boolean = false
            private set

        private val TRANSIENT_SYSTEM_PACKAGES = setOf(
            "com.android.systemui",
        )

        private val TRANSIENT_CLASS_KEYWORDS = listOf(
            "VolumeDialog",
            "InputMethod",
            "PopupWindow",
            "Toast",
            "Tooltip",
            "StatusBarWindow",
            "NotificationShade",
        )
    }

    private lateinit var coordinator: TrackerRuntimeCoordinator
    private var receiverRegistered = false

    private val screenReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            when (intent?.action) {
                Intent.ACTION_SCREEN_OFF -> coordinator.onScreenOff()
                Intent.ACTION_USER_PRESENT -> coordinator.onUserPresent()
            }
        }
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        isServiceRunning = true
        coordinator = TrackerRuntimeCoordinator.getInstance(applicationContext)
        coordinator.onServiceConnected()

        if (!receiverRegistered) {
            val filter = IntentFilter().apply {
                addAction(Intent.ACTION_SCREEN_OFF)
                addAction(Intent.ACTION_USER_PRESENT)
            }
            ContextCompat.registerReceiver(
                this,
                screenReceiver,
                filter,
                ContextCompat.RECEIVER_EXPORTED,
            )
            receiverRegistered = true
        }
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null || event.eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) {
            return
        }

        val packageName = event.packageName?.toString()?.trim().orEmpty()
        if (packageName.isEmpty()) return

        val className = event.className?.toString().orEmpty()
        if (shouldIgnoreOverlay(packageName, className)) {
            return
        }

        coordinator.onForegroundPackageChanged(packageName)
    }

    override fun onInterrupt() {
        if (::coordinator.isInitialized) {
            coordinator.onServiceStopped()
        }
    }

    override fun onDestroy() {
        isServiceRunning = false
        if (receiverRegistered) {
            runCatching { unregisterReceiver(screenReceiver) }
            receiverRegistered = false
        }
        if (::coordinator.isInitialized) {
            coordinator.onServiceStopped()
        }
        super.onDestroy()
    }

    private fun shouldIgnoreOverlay(packageName: String, className: String): Boolean {
        if (TRANSIENT_SYSTEM_PACKAGES.contains(packageName)) {
            return true
        }
        if (TRANSIENT_CLASS_KEYWORDS.any { className.contains(it, ignoreCase = true) }) {
            return true
        }
        if (packageName == "android" && !className.contains("ResolverActivity", ignoreCase = true) &&
            !className.contains("ChooserActivity", ignoreCase = true)
        ) {
            return true
        }
        if (isEnabledImePackage(packageName)) {
            return true
        }
        return false
    }

    private fun isEnabledImePackage(packageName: String): Boolean {
        val imm = getSystemService(Context.INPUT_METHOD_SERVICE) as? InputMethodManager ?: return false
        return imm.enabledInputMethodList.any { it.packageName == packageName }
    }
}
