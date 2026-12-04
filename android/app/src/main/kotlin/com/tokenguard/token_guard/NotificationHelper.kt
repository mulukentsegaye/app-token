package com.tokenguard.token_guard

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat

class NotificationHelper(private val context: Context) {

    companion object {
        const val LIVE_CHANNEL_ID = "token_live_counter"
        const val ALERT_CHANNEL_ID = "token_budget_alerts"
        const val LIVE_NOTIFICATION_ID = 41001
        private const val ALERT_NOTIFICATION_BASE_ID = 42000
    }

    private val notificationManager =
        context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    init {
        ensureChannels()
    }

    private fun ensureChannels() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val liveChannel = NotificationChannel(
                LIVE_CHANNEL_ID,
                "Live App Time Counter",
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "Shows real-time Time Token usage only while a tracked app is open."
                setSound(null, null)
                enableVibration(false)
                setShowBadge(false)
            }

            val alertChannel = NotificationChannel(
                ALERT_CHANNEL_ID,
                "Token Budget Alerts",
                NotificationManager.IMPORTANCE_DEFAULT,
            ).apply {
                description = "Subtle nudges when a daily or weekly Time Token budget hits 80% or 100%."
                enableVibration(true)
            }

            notificationManager.createNotificationChannel(liveChannel)
            notificationManager.createNotificationChannel(alertChannel)
        }
    }

    fun hasNotificationPermission(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val granted = ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.POST_NOTIFICATIONS,
            ) == PackageManager.PERMISSION_GRANTED
            if (!granted) return false
        }
        return NotificationManagerCompat.from(context).areNotificationsEnabled()
    }

    fun postOrUpdateLiveNotification(
        appName: String,
        sessionSeconds: Int,
        dailyUsedSeconds: Int,
        dailyLimitSeconds: Int,
        weeklyUsedSeconds: Int,
        weeklyLimitSeconds: Int,
        showRemaining: Boolean,
    ) {
        if (!hasNotificationPermission()) return

        val dailyUsedPct = DurationFormatHelper.usedPercent(dailyUsedSeconds, dailyLimitSeconds)
        val weeklyUsedPct = DurationFormatHelper.usedPercent(weeklyUsedSeconds, weeklyLimitSeconds)
        val dailyLeftSeconds = (dailyLimitSeconds - dailyUsedSeconds).coerceAtLeast(0)
        val weeklyLeftSeconds = (weeklyLimitSeconds - weeklyUsedSeconds).coerceAtLeast(0)

        val title = "$appName • Active Session (${DurationFormatHelper.formatLiveTimer(sessionSeconds)})"

        val body = if (showRemaining) {
            val dailyRemPct = DurationFormatHelper.remainingPercent(dailyUsedSeconds, dailyLimitSeconds)
            val weeklyRemPct = DurationFormatHelper.remainingPercent(weeklyUsedSeconds, weeklyLimitSeconds)
            "Daily: ${DurationFormatHelper.formatCompactBudget(dailyLeftSeconds)} / " +
                "${DurationFormatHelper.formatCompactBudget(dailyLimitSeconds)} left ($dailyRemPct%)  |  " +
                "Weekly: ${DurationFormatHelper.formatCompactBudget(weeklyLeftSeconds)} / " +
                "${DurationFormatHelper.formatCompactBudget(weeklyLimitSeconds)} left ($weeklyRemPct%)"
        } else {
            "Daily: ${DurationFormatHelper.formatCompactBudget(dailyLeftSeconds)} / " +
                "${DurationFormatHelper.formatCompactBudget(dailyLimitSeconds)} left ($dailyUsedPct%)  |  " +
                "Weekly: ${DurationFormatHelper.formatCompactBudget(weeklyUsedSeconds)} / " +
                "${DurationFormatHelper.formatCompactBudget(weeklyLimitSeconds)} ($weeklyUsedPct%)"
        }

        val builder = NotificationCompat.Builder(context, LIVE_CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_token)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setShowWhen(false)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_STATUS)
            .setProgress(100, dailyUsedPct.coerceIn(0, 100), false)
            .setContentIntent(createLaunchPendingIntent())

        notificationManager.notify(LIVE_NOTIFICATION_ID, builder.build())
    }

    fun cancelLiveNotification() {
        notificationManager.cancel(LIVE_NOTIFICATION_ID)
    }

    fun postThresholdAlert(
        packageName: String,
        appName: String,
        periodLabel: String,
        thresholdPercent: Int,
        remainingSeconds: Int,
    ) {
        if (!hasNotificationPermission()) return

        val title = if (thresholdPercent >= 100) {
            "$appName $periodLabel tokens depleted"
        } else {
            "$appName reached $thresholdPercent% of $periodLabel budget"
        }

        val body = if (thresholdPercent >= 100) {
            "You've used 100% of your $periodLabel Time Token budget for $appName."
        } else {
            "${DurationFormatHelper.formatCompactBudget(remainingSeconds)} left in your $periodLabel budget."
        }

        val alertId = ALERT_NOTIFICATION_BASE_ID +
            ((packageName.hashCode() * 31 + periodLabel.hashCode() + thresholdPercent) and 0x0FFF)

        val builder = NotificationCompat.Builder(context, ALERT_CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_token)
            .setContentTitle(title)
            .setContentText(body)
            .setAutoCancel(true)
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .setTimeoutAfter(10_000L)
            .setContentIntent(createLaunchPendingIntent())

        notificationManager.notify(alertId, builder.build())
    }

    private fun createLaunchPendingIntent(): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        return PendingIntent.getActivity(
            context,
            0,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
