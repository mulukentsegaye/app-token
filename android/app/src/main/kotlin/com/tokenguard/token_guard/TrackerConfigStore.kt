package com.tokenguard.token_guard

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

class TrackerConfigStore(context: Context) {
    private val prefs = context.applicationContext.getSharedPreferences(
        "tokenguard_tracker_cache",
        Context.MODE_PRIVATE,
    )
    private val dbHelper = TokenGuardDbHelper.getInstance(context)

    companion object {
        private const val KEY_TRACKED_APPS = "tracked_apps_json"
        private const val KEY_SETTINGS = "tracker_settings_json"
        private const val KEY_HAS_SYNCED_APPS = "has_synced_apps"
        private const val KEY_ALERT_PREFIX = "alert_fired_"
    }

    fun saveFromFlutter(apps: List<TrackedAppConfig>, settings: TrackerSettings) {
        val appsJson = JSONArray()
        for (app in apps) {
            appsJson.put(
                JSONObject().apply {
                    put("packageName", app.packageName)
                    put("appName", app.appName)
                    put("dailyLimitSeconds", app.dailyLimitSeconds)
                    put("weeklyLimitSeconds", app.weeklyLimitSeconds)
                    put("isActive", app.isActive)
                },
            )
        }
        val settingsJson = JSONObject().apply {
            put("weekStartDay", settings.weekStartDay)
            put("showRemaining", settings.showRemaining)
            put("warningThresholdPercent", settings.warningThresholdPercent)
            put("depletedThresholdPercent", settings.depletedThresholdPercent)
            put("alertsEnabled", settings.alertsEnabled)
        }
        prefs.edit()
            .putString(KEY_TRACKED_APPS, appsJson.toString())
            .putString(KEY_SETTINGS, settingsJson.toString())
            .putBoolean(KEY_HAS_SYNCED_APPS, true)
            .apply()
    }

    fun loadTrackedApps(): Map<String, TrackedAppConfig> {
        val cached = prefs.getString(KEY_TRACKED_APPS, null)
        if (cached != null && prefs.getBoolean(KEY_HAS_SYNCED_APPS, false)) {
            return parseAppsJson(cached)
        }
        val fromDb = dbHelper.loadTrackedApps()
        val settings = dbHelper.loadSettings()
        if (fromDb.isNotEmpty()) {
            saveFromFlutter(fromDb, settings)
        }
        return fromDb.associateBy { it.packageName }
    }

    fun loadSettings(): TrackerSettings {
        val raw = prefs.getString(KEY_SETTINGS, null) ?: return dbHelper.loadSettings()
        return try {
            val obj = JSONObject(raw)
            TrackerSettings(
                weekStartDay = obj.optString("weekStartDay", "monday"),
                showRemaining = obj.optBoolean("showRemaining", false),
                warningThresholdPercent = obj.optInt("warningThresholdPercent", 80),
                depletedThresholdPercent = obj.optInt("depletedThresholdPercent", 100),
                alertsEnabled = obj.optBoolean("alertsEnabled", true),
            )
        } catch (_: Exception) {
            dbHelper.loadSettings()
        }
    }

    fun hasAlertFired(scopeKey: String): Boolean {
        return prefs.getBoolean("$KEY_ALERT_PREFIX$scopeKey", false)
    }

    fun markAlertFired(scopeKey: String) {
        prefs.edit().putBoolean("$KEY_ALERT_PREFIX$scopeKey", true).apply()
    }

    private fun parseAppsJson(raw: String): Map<String, TrackedAppConfig> {
        return try {
            val arr = JSONArray(raw)
            val map = mutableMapOf<String, TrackedAppConfig>()
            for (i in 0 until arr.length()) {
                val obj = arr.getJSONObject(i)
                val pkg = obj.optString("packageName", "")
                if (pkg.isNotEmpty()) {
                    map[pkg] = TrackedAppConfig(
                        packageName = pkg,
                        appName = obj.optString("appName", pkg),
                        dailyLimitSeconds = obj.optInt("dailyLimitSeconds", 3600),
                        weeklyLimitSeconds = obj.optInt("weeklyLimitSeconds", 25200),
                        isActive = obj.optBoolean("isActive", true),
                    )
                }
            }
            map
        } catch (_: Exception) {
            emptyMap()
        }
    }
}
