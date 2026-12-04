import 'dart:ui';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:token_guard/app.dart';
import 'package:token_guard/core/utils/date_time_utils.dart';
import 'package:token_guard/data/services/native_tracker_service.dart';
import 'package:token_guard/domain/models/app_settings.dart';
import 'package:token_guard/domain/models/app_usage_summary.dart';
import 'package:token_guard/domain/models/backup_payload.dart';
import 'package:token_guard/domain/models/installed_app_info.dart';
import 'package:token_guard/domain/models/live_tracking_state.dart';
import 'package:token_guard/domain/models/permission_status.dart';
import 'package:token_guard/domain/models/tracked_app.dart';
import 'package:token_guard/domain/models/usage_session.dart';
import 'package:token_guard/domain/repositories/token_repository.dart';
import 'package:token_guard/presentation/providers/repository_providers.dart';

class _InMemoryTokenRepository implements TokenRepository {
  final Map<String, TrackedApp> _apps = {};
  final List<UsageSession> _sessions = [];
  AppSettings _settings = const AppSettings();
  int _seq = 0;

  @override
  Future<void> close() async {}

  @override
  Future<BackupPayload> exportBackup() async {
    return BackupPayload(
      schemaVersion: 1,
      exportedAt: DateTime.now().toUtc(),
      trackedApps: await getTrackedApps(),
      usageSessions: List.unmodifiable(_sessions),
      settings: _settings,
    );
  }

  @override
  Future<Map<String, int>> getDailyUsageByPackage(String localDateKey) async {
    final result = <String, int>{};
    for (final s in _sessions) {
      if (s.localDate == localDateKey && s.deletedAt == null) {
        result[s.packageName] = (result[s.packageName] ?? 0) + s.durationSeconds;
      }
    }
    return result;
  }

  @override
  Future<List<DailyUsagePoint>> getDailySeriesForApp({
    required String packageName,
    required DateTime anchorDate,
    int days = 7,
  }) async {
    final dates = DateTimeUtils.lastNDays(anchorDate, days);
    return dates.map((d) {
      final key = DateTimeUtils.toLocalDateKey(d);
      final total = _sessions
          .where((s) => s.packageName == packageName && s.localDate == key)
          .fold<int>(0, (sum, s) => sum + s.durationSeconds);
      return DailyUsagePoint(date: d, localDateKey: key, usedSeconds: total);
    }).toList();
  }

  @override
  Future<List<UsageSession>> getRecentSessionsForApp({
    required String packageName,
    int limit = 30,
  }) async {
    return _sessions
        .where((s) => s.packageName == packageName)
        .take(limit)
        .toList();
  }

  @override
  Future<AppSettings> getSettings() async => _settings;

  @override
  Future<TrackedApp?> getTrackedAppByPackage(String packageName) async {
    final app = _apps[packageName];
    if (app == null || app.isDeleted) return null;
    return app;
  }

  @override
  Future<List<TrackedApp>> getTrackedApps({bool includeDeleted = false}) async {
    return _apps.values
        .where((app) => includeDeleted || !app.isDeleted)
        .toList();
  }

  @override
  Future<Map<String, int>> getUsageTotalsForDateRange({
    required String startLocalDateKey,
    required String endLocalDateKey,
  }) async {
    final result = <String, int>{};
    for (final s in _sessions) {
      if (s.localDate.compareTo(startLocalDateKey) >= 0 &&
          s.localDate.compareTo(endLocalDateKey) <= 0) {
        result[s.packageName] = (result[s.packageName] ?? 0) + s.durationSeconds;
      }
    }
    return result;
  }

  @override
  Future<void> importBackup(BackupPayload payload) async {
    for (final app in payload.trackedApps) {
      _apps[app.packageName] = app;
    }
    _sessions.addAll(payload.usageSessions);
    _settings = payload.settings;
  }

  @override
  Future<List<UsageSession>> recordUsageSession({
    required String packageName,
    required DateTime startedAt,
    required DateTime endedAt,
  }) async {
    final now = DateTime.now().toUtc();
    final slices = DateTimeUtils.splitSessionByLocalMidnight(
      startedAt: startedAt,
      endedAt: endedAt,
    );
    final created = slices.map((slice) {
      _seq++;
      return UsageSession(
        id: 'session-$_seq',
        packageName: packageName,
        startedAt: slice.startedAtUtc,
        endedAt: slice.endedAtUtc,
        durationSeconds: slice.durationSeconds,
        localDate: slice.localDate,
        weekKey: slice.weekKey,
        createdAt: now,
        updatedAt: now,
      );
    }).toList();
    _sessions.addAll(created);
    return created;
  }

  @override
  Future<void> saveSettings(AppSettings settings) async {
    _settings = settings;
  }

  @override
  Future<TrackedApp> setTrackedAppActive({
    required String packageName,
    required bool isActive,
  }) async {
    final existing = _apps[packageName]!;
    final updated = existing.copyWith(
      isActive: isActive,
      updatedAt: DateTime.now().toUtc(),
    );
    _apps[packageName] = updated;
    return updated;
  }

  @override
  Future<void> softDeleteTrackedApp(String packageName) async {
    final existing = _apps[packageName];
    if (existing != null) {
      _apps[packageName] = existing.copyWith(
        isActive: false,
        deletedAt: DateTime.now().toUtc(),
      );
    }
  }

  @override
  Future<TrackedApp> upsertTrackedApp({
    required String packageName,
    required String appName,
    required int dailyLimitSeconds,
    required int weeklyLimitSeconds,
    bool isActive = true,
  }) async {
    final now = DateTime.now().toUtc();
    final existing = _apps[packageName];
    if (existing != null) {
      final updated = existing.copyWith(
        appName: appName,
        dailyLimitSeconds: dailyLimitSeconds,
        weeklyLimitSeconds: weeklyLimitSeconds,
        isActive: isActive,
        updatedAt: now,
        clearDeletedAt: true,
      );
      _apps[packageName] = updated;
      return updated;
    }
    _seq++;
    final created = TrackedApp(
      id: 'app-$_seq',
      packageName: packageName,
      appName: appName,
      dailyLimitSeconds: dailyLimitSeconds,
      weeklyLimitSeconds: weeklyLimitSeconds,
      isActive: isActive,
      createdAt: now,
      updatedAt: now,
    );
    _apps[packageName] = created;
    return created;
  }
}

class _FakeNativeTrackerService extends NativeTrackerService {
  @override
  Stream<TrackerNativeEvent> get trackerEvents => const Stream.empty();

  @override
  Future<NativePermissionStatus> getPermissionStatus() async {
    return const NativePermissionStatus(
      notificationsGranted: true,
      accessibilityEnabled: false,
      batteryOptimizationExempt: false,
      androidSdkInt: 35,
    );
  }

  @override
  Future<List<InstalledAppInfo>> getInstalledApps() async {
    return const [
      InstalledAppInfo(
        packageName: 'org.telegram.messenger',
        appName: 'Telegram',
      ),
      InstalledAppInfo(
        packageName: 'com.tencent.ig',
        appName: 'PUBG Mobile',
      ),
    ];
  }

  @override
  Future<void> syncNativeConfig({
    required List<TrackedApp> trackedApps,
    required AppSettings settings,
  }) async {}

  @override
  Future<LiveTrackingState> getLiveTrackingState() async {
    return const LiveTrackingState.idle();
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('renders dashboard, adds an app, opens detail & settings',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fakeRepo = _InMemoryTokenRepository();
    final fakeNative = _FakeNativeTrackerService();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenRepositoryProvider.overrideWithValue(fakeRepo),
          nativeTrackerServiceProvider.overrideWithValue(fakeNative),
        ],
        child: const TokenGuardApp(),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('TokenGuard'), findsOneWidget);
    expect(find.text('Complete Tracker Setup'), findsOneWidget);
    expect(find.text('Overall Token Health'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('No apps tracked yet'),
      200,
    );
    expect(find.text('No apps tracked yet'), findsOneWidget);

    // Open Add App sheet via FAB
    await tester.tap(find.text('Track App'));
    await tester.pumpAndSettle();

    expect(find.text('Select App to Track'), findsOneWidget);
    expect(find.text('Telegram'), findsOneWidget);
    expect(find.text('PUBG Mobile'), findsOneWidget);

    // Select Telegram and save default limits
    await tester.tap(find.text('Telegram'));
    await tester.pumpAndSettle();

    expect(find.text('Set Time Token Budget'), findsOneWidget);
    await tester.tap(find.text('Start Tracking App'));
    await tester.pumpAndSettle();

    // Verify Telegram card appears on dashboard
    await tester.scrollUntilVisible(find.text('Telegram'), 200);
    expect(find.text('Telegram'), findsOneWidget);

    // Open App Detail & Analytics screen
    await tester.tap(find.text('Telegram'));
    await tester.pumpAndSettle();

    expect(find.text('App Analytics'), findsOneWidget);
    expect(find.text('Daily Tokens'), findsOneWidget);
    expect(find.text('Weekly Tokens'), findsOneWidget);
    expect(find.text('Last 7 Days'), findsOneWidget);

    // Return to dashboard and open Settings
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    expect(find.text('Settings'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Cloud Sync (Supabase) — Coming Soon'),
      300,
    );
    expect(find.text('Cloud Sync (Supabase) — Coming Soon'), findsOneWidget);
  });
}
