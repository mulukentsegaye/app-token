import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/utils/date_time_utils.dart';
import '../../domain/models/app_settings.dart';
import 'repository_providers.dart';
import 'tracked_apps_provider.dart';

final settingsProvider =
    AsyncNotifierProvider<SettingsNotifier, AppSettings>(SettingsNotifier.new);

class SettingsNotifier extends AsyncNotifier<AppSettings> {
  @override
  Future<AppSettings> build() async {
    final repo = ref.watch(tokenRepositoryProvider);
    final settings = await repo.getSettings();
    return settings;
  }

  Future<void> updateSettings(AppSettings updated) async {
    final repo = ref.read(tokenRepositoryProvider);
    final native = ref.read(nativeTrackerServiceProvider);

    state = AsyncData(updated);
    await repo.saveSettings(updated);

    final trackedApps =
        ref.read(trackedAppsProvider).asData?.value ?? await repo.getTrackedApps();
    await native.syncNativeConfig(
      trackedApps: trackedApps,
      settings: updated,
    );
  }

  Future<void> setThemePreference(AppThemePreference preference) async {
    final current = state.asData?.value ?? const AppSettings();
    await updateSettings(current.copyWith(themePreference: preference));
  }

  Future<void> setDisplayMode(BudgetDisplayMode mode) async {
    final current = state.asData?.value ?? const AppSettings();
    await updateSettings(current.copyWith(displayMode: mode));
  }

  Future<void> setWeekStartDay(WeekStartDay day) async {
    final current = state.asData?.value ?? const AppSettings();
    await updateSettings(current.copyWith(weekStartDay: day));
  }

  Future<void> setAlertsEnabled(bool enabled) async {
    final current = state.asData?.value ?? const AppSettings();
    await updateSettings(current.copyWith(alertsEnabled: enabled));
  }
}
