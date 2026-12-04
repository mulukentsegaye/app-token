class LiveTrackingState {
  const LiveTrackingState({
    required this.isTracking,
    this.packageName,
    this.appName,
    this.sessionSeconds = 0,
    this.dailyBaseSeconds = 0,
    this.weeklyBaseSeconds = 0,
    this.dailyLimitSeconds = 0,
    this.weeklyLimitSeconds = 0,
  });

  const LiveTrackingState.idle() : this(isTracking: false);

  final bool isTracking;
  final String? packageName;
  final String? appName;
  final int sessionSeconds;
  final int dailyBaseSeconds;
  final int weeklyBaseSeconds;
  final int dailyLimitSeconds;
  final int weeklyLimitSeconds;

  int get liveDailyUsedSeconds => dailyBaseSeconds + sessionSeconds;
  int get liveWeeklyUsedSeconds => weeklyBaseSeconds + sessionSeconds;

  factory LiveTrackingState.fromChannelMap(Map<dynamic, dynamic> map) {
    return LiveTrackingState(
      isTracking: map['isTracking'] as bool? ?? false,
      packageName: map['packageName'] as String?,
      appName: map['appName'] as String?,
      sessionSeconds: (map['sessionSeconds'] as num?)?.toInt() ?? 0,
      dailyBaseSeconds: (map['dailyBaseSeconds'] as num?)?.toInt() ?? 0,
      weeklyBaseSeconds: (map['weeklyBaseSeconds'] as num?)?.toInt() ?? 0,
      dailyLimitSeconds: (map['dailyLimitSeconds'] as num?)?.toInt() ?? 0,
      weeklyLimitSeconds: (map['weeklyLimitSeconds'] as num?)?.toInt() ?? 0,
    );
  }
}
