import 'dart:typed_data';
import 'tracked_app.dart';
import 'usage_session.dart';

class DailyUsagePoint {
  const DailyUsagePoint({
    required this.date,
    required this.localDateKey,
    required this.usedSeconds,
  });

  final DateTime date;
  final String localDateKey;
  final int usedSeconds;
}

class AppUsageSummary {
  const AppUsageSummary({
    required this.app,
    required this.dailyUsedSeconds,
    required this.weeklyUsedSeconds,
    this.activeSessionSeconds = 0,
    this.isCurrentlyForeground = false,
    this.iconBytes,
  });

  final TrackedApp app;
  final int dailyUsedSeconds;
  final int weeklyUsedSeconds;
  final int activeSessionSeconds;
  final bool isCurrentlyForeground;
  final Uint8List? iconBytes;

  int get effectiveDailyUsedSeconds => dailyUsedSeconds + activeSessionSeconds;
  int get effectiveWeeklyUsedSeconds => weeklyUsedSeconds + activeSessionSeconds;
}

class AppDetailAnalytics {
  const AppDetailAnalytics({
    required this.summary,
    required this.last7Days,
    required this.recentSessions,
  });

  final AppUsageSummary summary;
  final List<DailyUsagePoint> last7Days;
  final List<UsageSession> recentSessions;
}

class OverallTokenHealth {
  const OverallTokenHealth({
    required this.totalDailyUsedSeconds,
    required this.totalDailyBudgetSeconds,
    required this.totalWeeklyUsedSeconds,
    required this.totalWeeklyBudgetSeconds,
    required this.activeAppCount,
    required this.pausedAppCount,
  });

  const OverallTokenHealth.empty()
      : totalDailyUsedSeconds = 0,
        totalDailyBudgetSeconds = 0,
        totalWeeklyUsedSeconds = 0,
        totalWeeklyBudgetSeconds = 0,
        activeAppCount = 0,
        pausedAppCount = 0;

  final int totalDailyUsedSeconds;
  final int totalDailyBudgetSeconds;
  final int totalWeeklyUsedSeconds;
  final int totalWeeklyBudgetSeconds;
  final int activeAppCount;
  final int pausedAppCount;
}
