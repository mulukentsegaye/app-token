import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/models/app_settings.dart';
import '../../domain/models/tracked_app.dart';
import 'repository_providers.dart';
import 'settings_provider.dart';

final trackedAppsProvider =
    AsyncNotifierProvider<TrackedAppsNotifier, List<TrackedApp>>(
  TrackedAppsNotifier.new,
);

class TrackedAppsNotifier extends AsyncNotifier<List<TrackedApp>> {
  @override
  Future<List<TrackedApp>> build() async {
    final repo = ref.watch(tokenRepositoryProvider);
    final apps = await repo.getTrackedApps();
    final settings = await ref.read(settingsProvider.future);
    await ref.read(nativeTrackerServiceProvider).syncNativeConfig(
          trackedApps: apps,
          settings: settings,
        );
    return apps;
  }

  Future<void> upsertTrackedApp({
    required String packageName,
    required String appName,
    required int dailyLimitSeconds,
    required int weeklyLimitSeconds,
    bool isActive = true,
  }) async {
    final repo = ref.read(tokenRepositoryProvider);
    await repo.upsertTrackedApp(
      packageName: packageName,
      appName: appName,
      dailyLimitSeconds: dailyLimitSeconds,
      weeklyLimitSeconds: weeklyLimitSeconds,
      isActive: isActive,
    );
    await _reloadAndSync();
  }

  Future<void> setActive({
    required String packageName,
    required bool isActive,
  }) async {
    final repo = ref.read(tokenRepositoryProvider);
    await repo.setTrackedAppActive(
      packageName: packageName,
      isActive: isActive,
    );
    await _reloadAndSync();
  }

  Future<void> removeTrackedApp(String packageName) async {
    final repo = ref.read(tokenRepositoryProvider);
    await repo.softDeleteTrackedApp(packageName);
    await _reloadAndSync();
  }

  Future<void> refreshFromStorage() async {
    await _reloadAndSync();
  }

  Future<void> _reloadAndSync() async {
    final repo = ref.read(tokenRepositoryProvider);
    final native = ref.read(nativeTrackerServiceProvider);
    final apps = await repo.getTrackedApps();
    final settings =
        ref.read(settingsProvider).asData?.value ?? const AppSettings();

    state = AsyncData(apps);
    await native.syncNativeConfig(
      trackedApps: apps,
      settings: settings,
    );
  }
}
