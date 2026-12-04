class ChannelConstants {
  ChannelConstants._();

  static const String methodChannel = 'com.tokenguard.token_guard/tracker';
  static const String eventChannel = 'com.tokenguard.token_guard/tracker_events';

  // MethodChannel methods
  static const String methodGetInstalledApps = 'getInstalledApps';
  static const String methodGetPermissionStatus = 'getPermissionStatus';
  static const String methodRequestNotificationPermission =
      'requestNotificationPermission';
  static const String methodOpenAccessibilitySettings =
      'openAccessibilitySettings';
  static const String methodRequestBatteryOptimizationExemption =
      'requestBatteryOptimizationExemption';
  static const String methodOpenNotificationSettings =
      'openNotificationSettings';
  static const String methodSyncNativeConfig = 'syncNativeConfig';
  static const String methodGetLiveTrackingState = 'getLiveTrackingState';
  static const String methodExportBackupJson = 'exportBackupJson';
  static const String methodImportBackupJson = 'importBackupJson';
}
