import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/utils/date_time_utils.dart';
import '../../domain/models/app_settings.dart';
import '../../domain/models/app_usage_summary.dart';
import '../../domain/models/usage_session.dart';
import 'installed_apps_provider.dart';
import 'live_tracker_provider.dart';
import 'repository_providers.dart';
import 'settings_provider.dart';
import 'tracked_apps_provider.dart';

class UsageTotals {
  const UsageTotals({
    required this.dailyByPackage,
    required this.weeklyByPackage,
  });

  final Map<String, int> dailyByPackage;
  final Map<String, int> weeklyByPackage;
}

class AppHistorySnapshot {
  const AppHistorySnapshot({
    required this.last7Days,
    required this.recentSessions,
  });

  final List<DailyUsagePoint> last7Days;
  final List<UsageSession> recentSessions;
}

final usageTotalsProvider = FutureProvider<UsageTotals>((ref) async {
  ref.watch(usageRefreshTickProvider);
  final settings = await ref.watch(settingsProvider.future);
  final repo = ref.watch(tokenRepositoryProvider);

  final now = DateTime.now();
  final todayKey = DateTimeUtils.toLocalDateKey(now);
  final weekStartKey = DateTimeUtils.toLocalDateKey(
    DateTimeUtils.startOfWeek(now, settings.weekStartDay),
  );
  final weekEndKey = DateTimeUtils.toLocalDateKey(
    DateTimeUtils.endOfWeek(now, settings.weekStartDay),
  );

  final daily = await repo.getDailyUsageByPackage(todayKey);
  final weekly = await repo.getUsageTotalsForDateRange(
    startLocalDateKey: weekStartKey,
    endLocalDateKey: weekEndKey,
  );

  return UsageTotals(
    dailyByPackage: daily,
    weeklyByPackage: weekly,
  );
});

final appSummariesProvider =
    Provider<AsyncValue<List<AppUsageSummary>>>((ref) {
  final appsAsync = ref.watch(trackedAppsProvider);
  final totalsAsync = ref.watch(usageTotalsProvider);
  final iconsMap = ref.watch(installedAppIconsMapProvider);
  final liveState = ref.watch(liveTrackerProvider);

  final appsError = appsAsync.asError;
  if (appsError != null) {
    return AsyncError(appsError.error, appsError.stackTrace);
  }
  final totalsError = totalsAsync.asError;
  if (totalsError != null) {
    return AsyncError(totalsError.error, totalsError.stackTrace);
  }

  final apps = appsAsync.asData?.value;
  final totals = totalsAsync.asData?.value;

  if (apps == null || totals == null) {
    return const AsyncLoading();
  }

  final summaries = apps.map((app) {
    final isForeground =
        liveState.isTracking && liveState.packageName == app.packageName;
    final activeSeconds = isForeground ? liveState.sessionSeconds : 0;

    return AppUsageSummary(
      app: app,
      dailyUsedSeconds: totals.dailyByPackage[app.packageName] ?? 0,
      weeklyUsedSeconds: totals.weeklyByPackage[app.packageName] ?? 0,
      activeSessionSeconds: activeSeconds,
      isCurrentlyForeground: isForeground,
      iconBytes: iconsMap[app.packageName],
    );
  }).toList();

  return AsyncData(summaries);
});

final overallTokenHealthProvider = Provider<OverallTokenHealth>((ref) {
  final summariesAsync = ref.watch(appSummariesProvider);
  return summariesAsync.maybeWhen(
    data: (summaries) {
      var totalDailyUsed = 0;
      var totalDailyBudget = 0;
      var totalWeeklyUsed = 0;
      var totalWeeklyBudget = 0;
      var activeCount = 0;
      var pausedCount = 0;

      for (final item in summaries) {
        totalDailyUsed += item.effectiveDailyUsedSeconds;
        totalWeeklyUsed += item.effectiveWeeklyUsedSeconds;
        if (item.app.isActive) {
          activeCount++;
          totalDailyBudget += item.app.dailyLimitSeconds;
          totalWeeklyBudget += item.app.weeklyLimitSeconds;
        } else {
          pausedCount++;
        }
      }

      return OverallTokenHealth(
        totalDailyUsedSeconds: totalDailyUsed,
        totalDailyBudgetSeconds: totalDailyBudget,
        totalWeeklyUsedSeconds: totalWeeklyUsed,
        totalWeeklyBudgetSeconds: totalWeeklyBudget,
        activeAppCount: activeCount,
        pausedAppCount: pausedCount,
      );
    },
    orElse: () => const OverallTokenHealth.empty(),
  );
});

final appHistorySnapshotProvider =
    FutureProvider.family<AppHistorySnapshot, String>((ref, packageName) async {
  ref.watch(usageRefreshTickProvider);
  final repo = ref.watch(tokenRepositoryProvider);
  final now = DateTime.now();

  final last7Days = await repo.getDailySeriesForApp(
    packageName: packageName,
    anchorDate: now,
    days: 7,
  );
  final recentSessions = await repo.getRecentSessionsForApp(
    packageName: packageName,
    limit: 25,
  );

  return AppHistorySnapshot(
    last7Days: last7Days,
    recentSessions: recentSessions,
  );
});

final appDetailAnalyticsProvider =
    Provider.family<AsyncValue<AppDetailAnalytics?>, String>(
  (ref, packageName) {
    final summariesAsync = ref.watch(appSummariesProvider);
    final historyAsync = ref.watch(appHistorySnapshotProvider(packageName));
    final settings =
        ref.watch(settingsProvider).asData?.value ?? const AppSettings();

    final summariesError = summariesAsync.asError;
    if (summariesError != null) {
      return AsyncError(summariesError.error, summariesError.stackTrace);
    }
    final historyError = historyAsync.asError;
    if (historyError != null) {
      return AsyncError(historyError.error, historyError.stackTrace);
    }

    final summaries = summariesAsync.asData?.value;
    final history = historyAsync.asData?.value;
    if (summaries == null || history == null) {
      return const AsyncLoading();
    }

    AppUsageSummary? summary;
    for (final item in summaries) {
      if (item.app.packageName == packageName) {
        summary = item;
        break;
      }
    }

    if (summary == null) {
      return const AsyncData(null);
    }

    // Add live active session seconds onto today's bar so the 7-day chart stays live.
    final todayKey = DateTimeUtils.toLocalDateKey(DateTime.now());
    final adjustedDays = history.last7Days.map((point) {
      if (point.localDateKey == todayKey && summary!.activeSessionSeconds > 0) {
        return DailyUsagePoint(
          date: point.date,
          localDateKey: point.localDateKey,
          usedSeconds: point.usedSeconds + summary.activeSessionSeconds,
        );
      }
      return point;
    }).toList();

    // Ensure settings dependency is retained so week boundary changes re-evaluate.
    final _ = settings.weekStartDay;

    return AsyncData(
      AppDetailAnalytics(
        summary: summary,
        last7Days: adjustedDays,
        recentSessions: history.recentSessions,
      ),
    );
  },
);
