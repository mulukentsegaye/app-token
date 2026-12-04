package com.tokenguard.token_guard

import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import kotlin.math.roundToInt

data class TrackedAppConfig(
    val packageName: String,
    val appName: String,
    val dailyLimitSeconds: Int,
    val weeklyLimitSeconds: Int,
    val isActive: Boolean,
)

data class TrackerSettings(
    val weekStartDay: String = "monday",
    val showRemaining: Boolean = false,
    val warningThresholdPercent: Int = 80,
    val depletedThresholdPercent: Int = 100,
    val alertsEnabled: Boolean = true,
)

data class LiveSessionSnapshot(
    val isTracking: Boolean = false,
    val packageName: String? = null,
    val appName: String? = null,
    val sessionSeconds: Int = 0,
    val dailyBaseSeconds: Int = 0,
    val weeklyBaseSeconds: Int = 0,
    val dailyLimitSeconds: Int = 0,
    val weeklyLimitSeconds: Int = 0,
) {
    fun toEventMap(eventType: String): Map<String, Any?> = mapOf(
        "eventType" to eventType,
        "isTracking" to isTracking,
        "packageName" to packageName,
        "appName" to appName,
        "sessionSeconds" to sessionSeconds,
        "dailyBaseSeconds" to dailyBaseSeconds,
        "weeklyBaseSeconds" to weeklyBaseSeconds,
        "dailyLimitSeconds" to dailyLimitSeconds,
        "weeklyLimitSeconds" to weeklyLimitSeconds,
    )
}

data class SessionSlice(
    val startedAtIsoUtc: String,
    val endedAtIsoUtc: String,
    val durationSeconds: Int,
    val localDate: String,
    val weekKey: String,
)

object DateWeekHelper {
    fun toUtcIsoString(millis: Long): String {
        val sdf = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS'Z'", Locale.US)
        sdf.timeZone = TimeZone.getTimeZone("UTC")
        return sdf.format(Date(millis))
    }

    fun toLocalDateKey(millis: Long): String {
        val sdf = SimpleDateFormat("yyyy-MM-dd", Locale.US)
        return sdf.format(Date(millis))
    }

    fun toIsoWeekKey(localCal: Calendar): String {
        val utcCal = Calendar.getInstance(TimeZone.getTimeZone("UTC"), Locale.US).apply {
            clear()
            set(
                localCal.get(Calendar.YEAR),
                localCal.get(Calendar.MONTH),
                localCal.get(Calendar.DAY_OF_MONTH),
            )
            firstDayOfWeek = Calendar.MONDAY
            minimalDaysInFirstWeek = 4
        }
        // Shift to Thursday of this ISO week to safely handle year boundaries.
        val dayOfWeek = utcCal.get(Calendar.DAY_OF_WEEK)
        val mondayBasedDay = if (dayOfWeek == Calendar.SUNDAY) 7 else dayOfWeek - 1
        utcCal.add(Calendar.DAY_OF_MONTH, 4 - mondayBasedDay)
        val isoYear = utcCal.get(Calendar.YEAR)
        val dayOfYear = utcCal.get(Calendar.DAY_OF_YEAR)
        val weekNumber = ((dayOfYear - 1) / 7) + 1
        return String.format(Locale.US, "%04d-W%02d", isoYear, weekNumber)
    }

    fun weekDateRangeKeys(nowMillis: Long, weekStartDay: String): Pair<String, String> {
        val targetStartDow = if (weekStartDay == "sunday") Calendar.SUNDAY else Calendar.MONDAY
        val cal = Calendar.getInstance().apply {
            timeInMillis = nowMillis
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        val currentDow = cal.get(Calendar.DAY_OF_WEEK)
        val diff = (currentDow - targetStartDow + 7) % 7
        cal.add(Calendar.DAY_OF_MONTH, -diff)
        val startKey = toLocalDateKey(cal.timeInMillis)
        cal.add(Calendar.DAY_OF_MONTH, 6)
        val endKey = toLocalDateKey(cal.timeInMillis)
        return startKey to endKey
    }

    fun splitByLocalMidnight(startMillis: Long, endMillis: Long): List<SessionSlice> {
        if (endMillis <= startMillis) return emptyList()
        val slices = mutableListOf<SessionSlice>()
        var cursorMillis = startMillis

        while (cursorMillis < endMillis) {
            val cursorCal = Calendar.getInstance().apply {
                timeInMillis = cursorMillis
            }
            val nextMidnightCal = Calendar.getInstance().apply {
                timeInMillis = cursorMillis
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
                add(Calendar.DAY_OF_MONTH, 1)
            }
            val segmentEndMillis = minOf(endMillis, nextMidnightCal.timeInMillis)
            val durationSeconds = ((segmentEndMillis - cursorMillis) / 1000L).toInt()
            if (durationSeconds > 0) {
                slices.add(
                    SessionSlice(
                        startedAtIsoUtc = toUtcIsoString(cursorMillis),
                        endedAtIsoUtc = toUtcIsoString(segmentEndMillis),
                        durationSeconds = durationSeconds,
                        localDate = toLocalDateKey(cursorMillis),
                        weekKey = toIsoWeekKey(cursorCal),
                    ),
                )
            }
            cursorMillis = segmentEndMillis
        }
        return slices
    }
}

object DurationFormatHelper {
    fun formatLiveTimer(totalSeconds: Int): String {
        val safe = totalSeconds.coerceAtLeast(0)
        val hours = safe / 3600
        val minutes = (safe % 3600) / 60
        val seconds = safe % 60
        return if (hours > 0) {
            String.format(Locale.US, "%dh %02dm %02ds", hours, minutes, seconds)
        } else {
            String.format(Locale.US, "%dm %02ds", minutes, seconds)
        }
    }

    fun formatCompactBudget(totalSeconds: Int): String {
        val safe = totalSeconds.coerceAtLeast(0)
        val totalMinutes = safe / 60
        val hours = totalMinutes / 60
        val minutes = totalMinutes % 60
        return when {
            hours == 0 -> "${minutes}m"
            minutes == 0 -> "${hours}h"
            else -> "${hours}h ${minutes}m"
        }
    }

    fun usedPercent(usedSeconds: Int, limitSeconds: Int): Int {
        if (limitSeconds <= 0) return if (usedSeconds > 0) 100 else 0
        return ((usedSeconds.toDouble() / limitSeconds.toDouble()) * 100.0)
            .roundToInt()
            .coerceAtLeast(0)
    }

    fun remainingPercent(usedSeconds: Int, limitSeconds: Int): Int {
        val used = usedPercent(usedSeconds, limitSeconds).coerceIn(0, 100)
        return (100 - used).coerceIn(0, 100)
    }
}
