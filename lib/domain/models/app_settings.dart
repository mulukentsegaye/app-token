import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/date_time_utils.dart';

enum AppThemePreference {
  system,
  light,
  dark;

  ThemeMode get themeMode {
    switch (this) {
      case AppThemePreference.system:
        return ThemeMode.system;
      case AppThemePreference.light:
        return ThemeMode.light;
      case AppThemePreference.dark:
        return ThemeMode.dark;
    }
  }

  static AppThemePreference fromStorage(String? raw) {
    switch (raw) {
      case 'light':
        return AppThemePreference.light;
      case 'dark':
        return AppThemePreference.dark;
      case 'system':
      default:
        return AppThemePreference.system;
    }
  }
}

enum BudgetDisplayMode {
  used,
  remaining;

  static BudgetDisplayMode fromStorage(String? raw) {
    return raw == 'remaining'
        ? BudgetDisplayMode.remaining
        : BudgetDisplayMode.used;
  }
}

class AppSettings {
  const AppSettings({
    this.themePreference = AppThemePreference.system,
    this.displayMode = BudgetDisplayMode.used,
    this.weekStartDay = WeekStartDay.monday,
    this.warningThresholdPercent = AppConstants.defaultWarningThresholdPercent,
    this.depletedThresholdPercent = AppConstants.defaultDepletedThresholdPercent,
    this.alertsEnabled = true,
  });

  final AppThemePreference themePreference;
  final BudgetDisplayMode displayMode;
  final WeekStartDay weekStartDay;
  final int warningThresholdPercent;
  final int depletedThresholdPercent;
  final bool alertsEnabled;

  static const String keyThemeMode = 'theme_mode';
  static const String keyDisplayMode = 'display_mode';
  static const String keyWeekStartDay = 'week_start_day';
  static const String keyWarningThreshold = 'warning_threshold_percent';
  static const String keyDepletedThreshold = 'depleted_threshold_percent';
  static const String keyAlertsEnabled = 'alerts_enabled';

  AppSettings copyWith({
    AppThemePreference? themePreference,
    BudgetDisplayMode? displayMode,
    WeekStartDay? weekStartDay,
    int? warningThresholdPercent,
    int? depletedThresholdPercent,
    bool? alertsEnabled,
  }) {
    return AppSettings(
      themePreference: themePreference ?? this.themePreference,
      displayMode: displayMode ?? this.displayMode,
      weekStartDay: weekStartDay ?? this.weekStartDay,
      warningThresholdPercent:
          warningThresholdPercent ?? this.warningThresholdPercent,
      depletedThresholdPercent:
          depletedThresholdPercent ?? this.depletedThresholdPercent,
      alertsEnabled: alertsEnabled ?? this.alertsEnabled,
    );
  }

  Map<String, String> toKeyValueMap() {
    return {
      keyThemeMode: themePreference.name,
      keyDisplayMode: displayMode.name,
      keyWeekStartDay: weekStartDay.storageValue,
      keyWarningThreshold: warningThresholdPercent.toString(),
      keyDepletedThreshold: depletedThresholdPercent.toString(),
      keyAlertsEnabled: alertsEnabled.toString(),
    };
  }

  factory AppSettings.fromKeyValueMap(Map<String, String> map) {
    return AppSettings(
      themePreference: AppThemePreference.fromStorage(map[keyThemeMode]),
      displayMode: BudgetDisplayMode.fromStorage(map[keyDisplayMode]),
      weekStartDay: WeekStartDay.fromStorage(map[keyWeekStartDay]),
      warningThresholdPercent: int.tryParse(map[keyWarningThreshold] ?? '') ??
          AppConstants.defaultWarningThresholdPercent,
      depletedThresholdPercent:
          int.tryParse(map[keyDepletedThreshold] ?? '') ??
              AppConstants.defaultDepletedThresholdPercent,
      alertsEnabled: (map[keyAlertsEnabled] ?? 'true') != 'false',
    );
  }

  Map<String, dynamic> toNativeConfigMap() {
    return {
      'weekStartDay': weekStartDay.storageValue,
      'showRemaining': displayMode == BudgetDisplayMode.remaining,
      'warningThresholdPercent': warningThresholdPercent,
      'depletedThresholdPercent': depletedThresholdPercent,
      'alertsEnabled': alertsEnabled,
    };
  }
}
