import 'package:flutter_test/flutter_test.dart';
import 'package:token_guard/core/utils/budget_status.dart';
import 'package:token_guard/core/utils/date_time_utils.dart';
import 'package:token_guard/core/utils/duration_formatter.dart';
import 'package:token_guard/domain/models/app_settings.dart';
import 'package:token_guard/domain/models/backup_payload.dart';
import 'package:token_guard/domain/models/tracked_app.dart';
import 'package:token_guard/domain/models/usage_session.dart';

void main() {
  test('TrackedApp serializes Supabase-ready fields and soft deletes', () {
    final now = DateTime.utc(2026, 12, 4, 12, 0, 0);
    final app = TrackedApp(
      id: '11111111-1111-4111-8111-111111111111',
      packageName: 'org.telegram.messenger',
      appName: 'Telegram',
      dailyLimitSeconds: 3600,
      weeklyLimitSeconds: 25200,
      isActive: true,
      createdAt: now,
      updatedAt: now,
      isSynced: false,
      deletedAt: null,
    );

    final dbMap = app.toDbMap();
    expect(dbMap.keys, containsAll([
      'id',
      'package_name',
      'app_name',
      'daily_limit_seconds',
      'weekly_limit_seconds',
      'is_active',
      'created_at',
      'updated_at',
      'is_synced',
      'deleted_at',
    ]));
    expect(dbMap['is_synced'], 0);
    expect(dbMap['is_active'], 1);

    final restored = TrackedApp.fromDbMap(dbMap);
    expect(restored, app);
    expect(restored.isDeleted, isFalse);

    final deleted = restored.copyWith(deletedAt: now);
    expect(deleted.isDeleted, isTrue);
  });

  test('splits overnight usage sessions cleanly across local midnight', () {
    final start = DateTime(2026, 12, 4, 23, 55, 0);
    final end = DateTime(2026, 12, 5, 0, 10, 0);

    final slices = DateTimeUtils.splitSessionByLocalMidnight(
      startedAt: start,
      endedAt: end,
    );

    expect(slices, hasLength(2));
    expect(slices[0].localDate, '2026-12-04');
    expect(slices[0].durationSeconds, 300);
    expect(slices[1].localDate, '2026-12-05');
    expect(slices[1].durationSeconds, 600);
    expect(slices[0].weekKey, matches(RegExp(r'^\d{4}-W\d{2}$')));
  });

  test('splits multi-day sessions across multiple midnights accurately', () {
    final start = DateTime(2026, 12, 3, 23, 50, 0);
    final end = DateTime(2026, 12, 5, 0, 5, 0);

    final slices = DateTimeUtils.splitSessionByLocalMidnight(
      startedAt: start,
      endedAt: end,
    );

    expect(slices, hasLength(3));
    expect(slices[0].localDate, '2026-12-03');
    expect(slices[0].durationSeconds, 600);
    expect(slices[1].localDate, '2026-12-04');
    expect(slices[1].durationSeconds, 86400);
    expect(slices[2].localDate, '2026-12-05');
    expect(slices[2].durationSeconds, 300);
  });

  test('computes Monday vs Sunday week boundaries accurately', () {
    // Sunday Dec 6, 2026
    final sunday = DateTime(2026, 12, 6, 15, 0);
    expect(
      DateTimeUtils.toLocalDateKey(
        DateTimeUtils.startOfWeek(sunday, WeekStartDay.monday),
      ),
      '2026-11-30',
    );
    expect(
      DateTimeUtils.toLocalDateKey(
        DateTimeUtils.startOfWeek(sunday, WeekStartDay.sunday),
      ),
      '2026-12-06',
    );
  });

  test('BackupPayload JSON round-trip preserves apps, sessions, and settings',
      () {
    final now = DateTime.utc(2026, 12, 4, 10, 45);
    final payload = BackupPayload(
      schemaVersion: 1,
      exportedAt: now,
      trackedApps: [
        TrackedApp(
          id: 'app-uuid-1',
          packageName: 'org.telegram.messenger',
          appName: 'Telegram',
          dailyLimitSeconds: 7200,
          weeklyLimitSeconds: 36000,
          isActive: true,
          createdAt: now,
          updatedAt: now,
        ),
      ],
      usageSessions: [
        UsageSession(
          id: 'session-uuid-1',
          packageName: 'org.telegram.messenger',
          startedAt: DateTime.utc(2026, 12, 4, 10, 0),
          endedAt: now,
          durationSeconds: 2700,
          localDate: '2026-12-04',
          weekKey: '2026-W49',
          createdAt: now,
          updatedAt: now,
        ),
      ],
      settings: const AppSettings(
        themePreference: AppThemePreference.dark,
        displayMode: BudgetDisplayMode.remaining,
        weekStartDay: WeekStartDay.sunday,
      ),
    );

    final parsed = BackupPayload.fromJsonString(payload.toPrettyJson());
    expect(parsed.schemaVersion, 1);
    expect(parsed.trackedApps, hasLength(1));
    expect(parsed.trackedApps.first.packageName, 'org.telegram.messenger');
    expect(parsed.usageSessions, hasLength(1));
    expect(parsed.usageSessions.first.durationSeconds, 2700);
    expect(parsed.settings.themePreference, AppThemePreference.dark);
    expect(parsed.settings.displayMode, BudgetDisplayMode.remaining);
    expect(parsed.settings.weekStartDay, WeekStartDay.sunday);
  });

  test('formats durations, percentages, and budget health statuses properly',
      () {
    expect(DurationFormatter.formatHoursMinutes(4500), '1h 15m');
    expect(DurationFormatter.formatHoursMinutes(7200), '2h 00m');
    expect(DurationFormatter.formatLiveTimer(754), '12m 34s');
    expect(DurationFormatter.usedPercent(2700, 7200), 38);
    expect(DurationFormatter.remainingPercent(2700, 7200), 62);
    expect(BudgetHealthStatus.fromRatio(0.50), BudgetHealthStatus.healthy);
    expect(BudgetHealthStatus.fromRatio(0.75), BudgetHealthStatus.warning);
    expect(BudgetHealthStatus.fromRatio(1.00), BudgetHealthStatus.depleted);
  });
}
