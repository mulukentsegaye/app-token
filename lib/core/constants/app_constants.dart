class AppConstants {
  AppConstants._();

  static const String appName = 'TokenGuard';
  static const String databaseName = 'token_guard.db';
  static const int databaseVersion = 1;

  // Duration limits (15m to 12h daily, up to 84h weekly)
  static const int minDailyLimitSeconds = 15 * 60;
  static const int maxDailyLimitSeconds = 12 * 60 * 60;
  static const int minWeeklyLimitSeconds = 15 * 60;
  static const int maxWeeklyLimitSeconds = 84 * 60 * 60;
  static const int defaultDailyLimitSeconds = 60 * 60; // 1h

  // Alert threshold defaults
  static const int defaultWarningThresholdPercent = 80;
  static const int defaultDepletedThresholdPercent = 100;
}
