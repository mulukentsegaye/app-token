import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/date_time_utils.dart';
import '../../domain/models/app_settings.dart';
import '../../domain/models/app_usage_summary.dart';
import '../../domain/models/backup_payload.dart';
import '../../domain/models/tracked_app.dart';
import '../../domain/models/usage_session.dart';
import '../../domain/repositories/token_repository.dart';
import '../database/token_guard_database.dart';

class LocalTokenRepository implements TokenRepository {
  LocalTokenRepository({
    required TokenGuardDatabase database,
    Uuid? uuid,
    DateTime Function()? clock,
  })  : _dbProvider = database,
        _uuid = uuid ?? const Uuid(),
        _clock = clock ?? DateTime.now;

  final TokenGuardDatabase _dbProvider;
  final Uuid _uuid;
  final DateTime Function() _clock;

  Future<Database> get _db => _dbProvider.database;

  @override
  Future<List<TrackedApp>> getTrackedApps({bool includeDeleted = false}) async {
    final db = await _db;
    final rows = await db.query(
      'tracked_apps',
      where: includeDeleted ? null : 'deleted_at IS NULL',
      orderBy: 'is_active DESC, app_name COLLATE NOCASE ASC',
    );
    return rows.map(TrackedApp.fromDbMap).toList();
  }

  @override
  Future<TrackedApp?> getTrackedAppByPackage(String packageName) async {
    final db = await _db;
    final rows = await db.query(
      'tracked_apps',
      where: 'package_name = ? AND deleted_at IS NULL',
      whereArgs: [packageName],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return TrackedApp.fromDbMap(rows.first);
  }

  @override
  Future<TrackedApp> upsertTrackedApp({
    required String packageName,
    required String appName,
    required int dailyLimitSeconds,
    required int weeklyLimitSeconds,
    bool isActive = true,
  }) async {
    final db = await _db;
    final nowUtc = _clock().toUtc();

    final existingRows = await db.query(
      'tracked_apps',
      where: 'package_name = ?',
      whereArgs: [packageName],
      limit: 1,
    );

    if (existingRows.isNotEmpty) {
      final existing = TrackedApp.fromDbMap(existingRows.first);
      final updated = existing.copyWith(
        appName: appName,
        dailyLimitSeconds: dailyLimitSeconds,
        weeklyLimitSeconds: weeklyLimitSeconds,
        isActive: isActive,
        updatedAt: nowUtc,
        isSynced: false,
        clearDeletedAt: true,
      );
      await db.update(
        'tracked_apps',
        updated.toDbMap(),
        where: 'id = ?',
        whereArgs: [updated.id],
      );
      return updated;
    }

    final created = TrackedApp(
      id: _uuid.v4(),
      packageName: packageName,
      appName: appName,
      dailyLimitSeconds: dailyLimitSeconds,
      weeklyLimitSeconds: weeklyLimitSeconds,
      isActive: isActive,
      createdAt: nowUtc,
      updatedAt: nowUtc,
      isSynced: false,
    );
    await db.insert('tracked_apps', created.toDbMap());
    return created;
  }

  @override
  Future<TrackedApp> setTrackedAppActive({
    required String packageName,
    required bool isActive,
  }) async {
    final db = await _db;
    final existing = await getTrackedAppByPackage(packageName);
    if (existing == null) {
      throw StateError('Tracked app not found for $packageName');
    }

    final updated = existing.copyWith(
      isActive: isActive,
      updatedAt: _clock().toUtc(),
      isSynced: false,
    );
    await db.update(
      'tracked_apps',
      updated.toDbMap(),
      where: 'id = ?',
      whereArgs: [updated.id],
    );
    return updated;
  }

  @override
  Future<void> softDeleteTrackedApp(String packageName) async {
    final db = await _db;
    final nowIso = _clock().toUtc().toIso8601String();
    await db.update(
      'tracked_apps',
      {
        'is_active': 0,
        'deleted_at': nowIso,
        'updated_at': nowIso,
        'is_synced': 0,
      },
      where: 'package_name = ?',
      whereArgs: [packageName],
    );
  }

  @override
  Future<List<UsageSession>> recordUsageSession({
    required String packageName,
    required DateTime startedAt,
    required DateTime endedAt,
  }) async {
    final slices = DateTimeUtils.splitSessionByLocalMidnight(
      startedAt: startedAt,
      endedAt: endedAt,
    );
    if (slices.isEmpty) return const [];

    final db = await _db;
    final nowUtc = _clock().toUtc();
    final sessions = <UsageSession>[];

    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final slice in slices) {
        final session = UsageSession(
          id: _uuid.v4(),
          packageName: packageName,
          startedAt: slice.startedAtUtc,
          endedAt: slice.endedAtUtc,
          durationSeconds: slice.durationSeconds,
          localDate: slice.localDate,
          weekKey: slice.weekKey,
          createdAt: nowUtc,
          updatedAt: nowUtc,
          isSynced: false,
        );
        sessions.add(session);
        batch.insert('usage_sessions', session.toDbMap());
      }
      await batch.commit(noResult: true);
    });

    return sessions;
  }

  @override
  Future<Map<String, int>> getDailyUsageByPackage(String localDateKey) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT package_name, COALESCE(SUM(duration_seconds), 0) AS total_seconds
      FROM usage_sessions
      WHERE local_date = ? AND deleted_at IS NULL
      GROUP BY package_name
      ''',
      [localDateKey],
    );
    return {
      for (final row in rows)
        row['package_name']! as String: (row['total_seconds']! as num).toInt(),
    };
  }

  @override
  Future<Map<String, int>> getUsageTotalsForDateRange({
    required String startLocalDateKey,
    required String endLocalDateKey,
  }) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT package_name, COALESCE(SUM(duration_seconds), 0) AS total_seconds
      FROM usage_sessions
      WHERE local_date >= ? AND local_date <= ? AND deleted_at IS NULL
      GROUP BY package_name
      ''',
      [startLocalDateKey, endLocalDateKey],
    );
    return {
      for (final row in rows)
        row['package_name']! as String: (row['total_seconds']! as num).toInt(),
    };
  }

  @override
  Future<List<DailyUsagePoint>> getDailySeriesForApp({
    required String packageName,
    required DateTime anchorDate,
    int days = 7,
  }) async {
    final db = await _db;
    final dates = DateTimeUtils.lastNDays(anchorDate, days);
    final startKey = DateTimeUtils.toLocalDateKey(dates.first);
    final endKey = DateTimeUtils.toLocalDateKey(dates.last);

    final rows = await db.rawQuery(
      '''
      SELECT local_date, COALESCE(SUM(duration_seconds), 0) AS total_seconds
      FROM usage_sessions
      WHERE package_name = ?
        AND local_date >= ?
        AND local_date <= ?
        AND deleted_at IS NULL
      GROUP BY local_date
      ''',
      [packageName, startKey, endKey],
    );

    final byDate = <String, int>{
      for (final row in rows)
        row['local_date']! as String: (row['total_seconds']! as num).toInt(),
    };

    return [
      for (final date in dates)
        DailyUsagePoint(
          date: date,
          localDateKey: DateTimeUtils.toLocalDateKey(date),
          usedSeconds: byDate[DateTimeUtils.toLocalDateKey(date)] ?? 0,
        ),
    ];
  }

  @override
  Future<List<UsageSession>> getRecentSessionsForApp({
    required String packageName,
    int limit = 30,
  }) async {
    final db = await _db;
    final rows = await db.query(
      'usage_sessions',
      where: 'package_name = ? AND deleted_at IS NULL',
      whereArgs: [packageName],
      orderBy: 'started_at DESC',
      limit: limit,
    );
    return rows.map(UsageSession.fromDbMap).toList();
  }

  @override
  Future<AppSettings> getSettings() async {
    final db = await _db;
    final rows = await db.query(
      'app_settings',
      where: 'deleted_at IS NULL',
    );
    if (rows.isEmpty) {
      return const AppSettings();
    }
    final map = <String, String>{
      for (final row in rows)
        row['setting_key']! as String: row['setting_value']! as String,
    };
    return AppSettings.fromKeyValueMap(map);
  }

  @override
  Future<void> saveSettings(AppSettings settings) async {
    final db = await _db;
    await db.transaction((txn) async {
      await _saveSettingsWithExecutor(txn, settings);
    });
  }

  Future<void> _saveSettingsWithExecutor(
    DatabaseExecutor executor,
    AppSettings settings,
  ) async {
    final nowIso = _clock().toUtc().toIso8601String();
    final kv = settings.toKeyValueMap();

    for (final entry in kv.entries) {
      final existing = await executor.query(
        'app_settings',
        columns: ['id', 'created_at'],
        where: 'setting_key = ?',
        whereArgs: [entry.key],
        limit: 1,
      );
      if (existing.isNotEmpty) {
        await executor.update(
          'app_settings',
          {
            'setting_value': entry.value,
            'updated_at': nowIso,
            'is_synced': 0,
            'deleted_at': null,
          },
          where: 'setting_key = ?',
          whereArgs: [entry.key],
        );
      } else {
        await executor.insert('app_settings', {
          'id': _uuid.v4(),
          'setting_key': entry.key,
          'setting_value': entry.value,
          'created_at': nowIso,
          'updated_at': nowIso,
          'is_synced': 0,
          'deleted_at': null,
        });
      }
    }
  }

  @override
  Future<BackupPayload> exportBackup() async {
    final db = await _db;
    final appRows = await db.query(
      'tracked_apps',
      where: 'deleted_at IS NULL',
    );
    final sessionRows = await db.query(
      'usage_sessions',
      where: 'deleted_at IS NULL',
      orderBy: 'started_at ASC',
    );
    final settings = await getSettings();

    return BackupPayload(
      schemaVersion: AppConstants.databaseVersion,
      exportedAt: _clock().toUtc(),
      trackedApps: appRows.map(TrackedApp.fromDbMap).toList(),
      usageSessions: sessionRows.map(UsageSession.fromDbMap).toList(),
      settings: settings,
    );
  }

  @override
  Future<void> importBackup(BackupPayload payload) async {
    final db = await _db;
    final nowIso = _clock().toUtc().toIso8601String();

    await db.transaction((txn) async {
      for (final app in payload.trackedApps) {
        final existingByPkg = await txn.query(
          'tracked_apps',
          columns: ['id'],
          where: 'package_name = ?',
          whereArgs: [app.packageName],
          limit: 1,
        );

        final map = app.copyWith(isSynced: false).toDbMap();
        if (existingByPkg.isNotEmpty) {
          final existingId = existingByPkg.first['id']! as String;
          map['id'] = existingId;
          map['updated_at'] = nowIso;
          await txn.update(
            'tracked_apps',
            map,
            where: 'id = ?',
            whereArgs: [existingId],
          );
        } else {
          await txn.insert(
            'tracked_apps',
            map,
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }

      final batch = txn.batch();
      for (final session in payload.usageSessions) {
        final map = session.toDbMap()..['is_synced'] = 0;
        batch.insert(
          'usage_sessions',
          map,
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
      await batch.commit(noResult: true);
      await _saveSettingsWithExecutor(txn, payload.settings);
    });
  }

  @override
  Future<void> close() => _dbProvider.close();
}
