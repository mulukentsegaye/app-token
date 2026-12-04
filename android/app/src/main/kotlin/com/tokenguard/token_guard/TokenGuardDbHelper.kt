package com.tokenguard.token_guard

import android.content.ContentValues
import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import java.util.UUID

class TokenGuardDbHelper(context: Context) :
    SQLiteOpenHelper(context.applicationContext, DATABASE_NAME, null, DATABASE_VERSION) {

    companion object {
        const val DATABASE_NAME = "token_guard.db"
        const val DATABASE_VERSION = 1

        @Volatile
        private var instance: TokenGuardDbHelper? = null

        fun getInstance(context: Context): TokenGuardDbHelper {
            return instance ?: synchronized(this) {
                instance ?: TokenGuardDbHelper(context).also { instance = it }
            }
        }
    }

    override fun onConfigure(db: SQLiteDatabase) {
        super.onConfigure(db)
        db.enableWriteAheadLogging()
        db.rawQuery("PRAGMA busy_timeout = 5000", null).close()
    }

    override fun onCreate(db: SQLiteDatabase) {
        db.execSQL(
            """
            CREATE TABLE IF NOT EXISTS tracked_apps (
                id TEXT PRIMARY KEY,
                package_name TEXT NOT NULL UNIQUE,
                app_name TEXT NOT NULL,
                daily_limit_seconds INTEGER NOT NULL,
                weekly_limit_seconds INTEGER NOT NULL,
                is_active INTEGER NOT NULL DEFAULT 1,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL,
                is_synced INTEGER NOT NULL DEFAULT 0,
                deleted_at TEXT
            )
            """.trimIndent(),
        )
        db.execSQL(
            """
            CREATE TABLE IF NOT EXISTS usage_sessions (
                id TEXT PRIMARY KEY,
                package_name TEXT NOT NULL,
                started_at TEXT NOT NULL,
                ended_at TEXT NOT NULL,
                duration_seconds INTEGER NOT NULL,
                local_date TEXT NOT NULL,
                week_key TEXT NOT NULL,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL,
                is_synced INTEGER NOT NULL DEFAULT 0,
                deleted_at TEXT
            )
            """.trimIndent(),
        )
        db.execSQL(
            """
            CREATE INDEX IF NOT EXISTS idx_usage_sessions_pkg_date
            ON usage_sessions (package_name, local_date)
            """.trimIndent(),
        )
        db.execSQL(
            """
            CREATE INDEX IF NOT EXISTS idx_usage_sessions_pkg_week
            ON usage_sessions (package_name, week_key)
            """.trimIndent(),
        )
        db.execSQL(
            """
            CREATE INDEX IF NOT EXISTS idx_usage_sessions_date
            ON usage_sessions (local_date)
            """.trimIndent(),
        )
        db.execSQL(
            """
            CREATE TABLE IF NOT EXISTS app_settings (
                id TEXT PRIMARY KEY,
                setting_key TEXT NOT NULL UNIQUE,
                setting_value TEXT NOT NULL,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL,
                is_synced INTEGER NOT NULL DEFAULT 0,
                deleted_at TEXT
            )
            """.trimIndent(),
        )
    }

    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) {
        if (oldVersion < 1) {
            onCreate(db)
        }
    }

    fun loadTrackedApps(): List<TrackedAppConfig> {
        val db = readableDatabase
        val result = mutableListOf<TrackedAppConfig>()
        db.rawQuery(
            """
            SELECT package_name, app_name, daily_limit_seconds, weekly_limit_seconds, is_active
            FROM tracked_apps
            WHERE deleted_at IS NULL
            """.trimIndent(),
            null,
        ).use { cursor ->
            while (cursor.moveToNext()) {
                result.add(
                    TrackedAppConfig(
                        packageName = cursor.getString(0),
                        appName = cursor.getString(1),
                        dailyLimitSeconds = cursor.getInt(2),
                        weeklyLimitSeconds = cursor.getInt(3),
                        isActive = cursor.getInt(4) == 1,
                    ),
                )
            }
        }
        return result
    }

    fun loadSettings(): TrackerSettings {
        val db = readableDatabase
        val map = mutableMapOf<String, String>()
        db.rawQuery(
            """
            SELECT setting_key, setting_value
            FROM app_settings
            WHERE deleted_at IS NULL
            """.trimIndent(),
            null,
        ).use { cursor ->
            while (cursor.moveToNext()) {
                map[cursor.getString(0)] = cursor.getString(1)
            }
        }
        return TrackerSettings(
            weekStartDay = map["week_start_day"] ?: "monday",
            showRemaining = map["display_mode"] == "remaining",
            warningThresholdPercent = map["warning_threshold_percent"]?.toIntOrNull() ?: 80,
            depletedThresholdPercent = map["depleted_threshold_percent"]?.toIntOrNull() ?: 100,
            alertsEnabled = (map["alerts_enabled"] ?: "true") != "false",
        )
    }

    fun getDailyUsedSeconds(packageName: String, localDateKey: String): Int {
        val db = readableDatabase
        db.rawQuery(
            """
            SELECT COALESCE(SUM(duration_seconds), 0)
            FROM usage_sessions
            WHERE package_name = ? AND local_date = ? AND deleted_at IS NULL
            """.trimIndent(),
            arrayOf(packageName, localDateKey),
        ).use { cursor ->
            return if (cursor.moveToFirst()) cursor.getInt(0) else 0
        }
    }

    fun getRangeUsedSeconds(
        packageName: String,
        startDateKey: String,
        endDateKey: String,
    ): Int {
        val db = readableDatabase
        db.rawQuery(
            """
            SELECT COALESCE(SUM(duration_seconds), 0)
            FROM usage_sessions
            WHERE package_name = ?
              AND local_date >= ?
              AND local_date <= ?
              AND deleted_at IS NULL
            """.trimIndent(),
            arrayOf(packageName, startDateKey, endDateKey),
        ).use { cursor ->
            return if (cursor.moveToFirst()) cursor.getInt(0) else 0
        }
    }

    fun insertCompletedSession(
        packageName: String,
        startMillis: Long,
        endMillis: Long,
    ): Int {
        val slices = DateWeekHelper.splitByLocalMidnight(startMillis, endMillis)
        if (slices.isEmpty()) return 0

        val nowIso = DateWeekHelper.toUtcIsoString(System.currentTimeMillis())
        val db = writableDatabase
        var totalRecorded = 0
        db.beginTransaction()
        try {
            for (slice in slices) {
                val values = ContentValues().apply {
                    put("id", UUID.randomUUID().toString())
                    put("package_name", packageName)
                    put("started_at", slice.startedAtIsoUtc)
                    put("ended_at", slice.endedAtIsoUtc)
                    put("duration_seconds", slice.durationSeconds)
                    put("local_date", slice.localDate)
                    put("week_key", slice.weekKey)
                    put("created_at", nowIso)
                    put("updated_at", nowIso)
                    put("is_synced", 0)
                    putNull("deleted_at")
                }
                db.insertOrThrow("usage_sessions", null, values)
                totalRecorded += slice.durationSeconds
            }
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
        return totalRecorded
    }
}
