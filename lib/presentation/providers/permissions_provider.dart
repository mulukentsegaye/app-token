import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/models/permission_status.dart';
import 'repository_providers.dart';

final permissionsProvider =
    AsyncNotifierProvider<PermissionsNotifier, NativePermissionStatus>(
  PermissionsNotifier.new,
);

class PermissionsNotifier extends AsyncNotifier<NativePermissionStatus> {
  @override
  Future<NativePermissionStatus> build() async {
    return ref.read(nativeTrackerServiceProvider).getPermissionStatus();
  }

  Future<void> refresh() async {
    final status =
        await ref.read(nativeTrackerServiceProvider).getPermissionStatus();
    state = AsyncData(status);
  }

  Future<bool> requestNotifications() async {
    final granted = await ref
        .read(nativeTrackerServiceProvider)
        .requestNotificationPermission();
    await refresh();
    return granted;
  }

  Future<void> openAccessibilitySettings() async {
    await ref.read(nativeTrackerServiceProvider).openAccessibilitySettings();
  }

  Future<void> requestBatteryOptimizationExemption() async {
    await ref
        .read(nativeTrackerServiceProvider)
        .requestBatteryOptimizationExemption();
  }

  Future<void> openNotificationSettings() async {
    await ref.read(nativeTrackerServiceProvider).openNotificationSettings();
  }
}
