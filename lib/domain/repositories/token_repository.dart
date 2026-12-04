import '../models/app_settings.dart';
import '../models/app_usage_summary.dart';
import '../models/backup_payload.dart';
import '../models/tracked_app.dart';
import '../models/usage_session.dart';

/// Clean repository abstraction so local SQLite persistence (`LocalTokenRepository`)
/// can be swapped or composed with remote cloud sync (`SupabaseSyncRepository`)
/// without changing business logic or UI layers.
abstract class TokenRepository {
  Future<List<TrackedApp>> getTrackedApps({bool includeDeleted = false});

  Future<TrackedApp?> getTrackedAppByPackage(String packageName);

  Future<TrackedApp> upsertTrackedApp({
    required String packageName,
    required String appName,
    required int dailyLimitSeconds,
    required int weeklyLimitSeconds,
    bool isActive = true,
  });

  Future<TrackedApp> setTrackedAppActive({
    required String packageName,
    required bool isActive,
  });

  Future<void> softDeleteTrackedApp(String packageName);

  /// Records a usage session, automatically splitting across local midnight
  /// boundaries if [startedAt] and [endedAt] span multiple calendar days.
  Future<List<UsageSession>> recordUsageSession({
    required String packageName,
    required DateTime startedAt,
    required DateTime endedAt,
  });

  Future<Map<String, int>> getDailyUsageByPackage(String localDateKey);

  Future<Map<String, int>> getUsageTotalsForDateRange({
    required String startLocalDateKey,
    required String endLocalDateKey,
  });

  Future<List<DailyUsagePoint>> getDailySeriesForApp({
    required String packageName,
    required DateTime anchorDate,
    int days = 7,
  });

  Future<List<UsageSession>> getRecentSessionsForApp({
    required String packageName,
    int limit = 30,
  });

  Future<AppSettings> getSettings();

  Future<void> saveSettings(AppSettings settings);

  Future<BackupPayload> exportBackup();

  Future<void> importBackup(BackupPayload payload);

  Future<void> close();
}
