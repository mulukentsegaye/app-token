class NativePermissionStatus {
  const NativePermissionStatus({
    required this.notificationsGranted,
    required this.accessibilityEnabled,
    required this.batteryOptimizationExempt,
    required this.androidSdkInt,
  });

  const NativePermissionStatus.unknown()
      : notificationsGranted = false,
        accessibilityEnabled = false,
        batteryOptimizationExempt = false,
        androidSdkInt = 0;

  final bool notificationsGranted;
  final bool accessibilityEnabled;
  final bool batteryOptimizationExempt;
  final int androidSdkInt;

  bool get allCoreGranted => notificationsGranted && accessibilityEnabled;

  bool get allRecommendedGranted =>
      notificationsGranted && accessibilityEnabled && batteryOptimizationExempt;

  factory NativePermissionStatus.fromChannelMap(Map<dynamic, dynamic> map) {
    return NativePermissionStatus(
      notificationsGranted: map['notificationsGranted'] as bool? ?? false,
      accessibilityEnabled: map['accessibilityEnabled'] as bool? ?? false,
      batteryOptimizationExempt:
          map['batteryOptimizationExempt'] as bool? ?? false,
      androidSdkInt: (map['androidSdkInt'] as num?)?.toInt() ?? 0,
    );
  }
}
