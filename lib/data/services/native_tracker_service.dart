import 'dart:async';
import 'package:flutter/services.dart';
import '../../core/constants/channel_constants.dart';
import '../../domain/models/app_settings.dart';
import '../../domain/models/installed_app_info.dart';
import '../../domain/models/live_tracking_state.dart';
import '../../domain/models/permission_status.dart';
import '../../domain/models/tracked_app.dart';

class TrackerNativeEvent {
  const TrackerNativeEvent({
    required this.type,
    required this.liveState,
  });

  final String type; // 'tick', 'sessionCompleted', 'stateChanged'
  final LiveTrackingState liveState;

  factory TrackerNativeEvent.fromChannelMap(Map<dynamic, dynamic> map) {
    return TrackerNativeEvent(
      type: map['eventType'] as String? ?? 'tick',
      liveState: LiveTrackingState.fromChannelMap(map),
    );
  }
}

class NativeTrackerService {
  NativeTrackerService({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  })  : _methodChannel =
            methodChannel ?? const MethodChannel(ChannelConstants.methodChannel),
        _eventChannel =
            eventChannel ?? const EventChannel(ChannelConstants.eventChannel);

  final MethodChannel _methodChannel;
  final EventChannel _eventChannel;
  Stream<TrackerNativeEvent>? _cachedStream;

  Stream<TrackerNativeEvent> get trackerEvents {
    _cachedStream ??= _eventChannel
        .receiveBroadcastStream()
        .where((event) => event is Map)
        .map((event) => TrackerNativeEvent.fromChannelMap(event as Map))
        .handleError((_) {});
    return _cachedStream!;
  }

  Future<List<InstalledAppInfo>> getInstalledApps() async {
    try {
      final result = await _methodChannel.invokeListMethod<dynamic>(
        ChannelConstants.methodGetInstalledApps,
      );
      if (result == null) return const [];
      return result
          .whereType<Map<dynamic, dynamic>>()
          .map(InstalledAppInfo.fromChannelMap)
          .where((app) => app.packageName.isNotEmpty)
          .toList();
    } on MissingPluginException {
      return const [];
    }
  }

  Future<NativePermissionStatus> getPermissionStatus() async {
    try {
      final result = await _methodChannel.invokeMapMethod<dynamic, dynamic>(
        ChannelConstants.methodGetPermissionStatus,
      );
      if (result == null) return const NativePermissionStatus.unknown();
      return NativePermissionStatus.fromChannelMap(result);
    } on MissingPluginException {
      return const NativePermissionStatus.unknown();
    }
  }

  Future<bool> requestNotificationPermission() async {
    try {
      final granted = await _methodChannel.invokeMethod<bool>(
        ChannelConstants.methodRequestNotificationPermission,
      );
      return granted ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<void> openAccessibilitySettings() async {
    try {
      await _methodChannel.invokeMethod<void>(
        ChannelConstants.methodOpenAccessibilitySettings,
      );
    } on MissingPluginException {
      // Ignore in widget tests / unsupported desktop targets.
    }
  }

  Future<void> requestBatteryOptimizationExemption() async {
    try {
      await _methodChannel.invokeMethod<void>(
        ChannelConstants.methodRequestBatteryOptimizationExemption,
      );
    } on MissingPluginException {
      // Ignore in widget tests / unsupported desktop targets.
    }
  }

  Future<void> openNotificationSettings() async {
    try {
      await _methodChannel.invokeMethod<void>(
        ChannelConstants.methodOpenNotificationSettings,
      );
    } on MissingPluginException {
      // Ignore in widget tests / unsupported desktop targets.
    }
  }

  Future<void> syncNativeConfig({
    required List<TrackedApp> trackedApps,
    required AppSettings settings,
  }) async {
    try {
      await _methodChannel.invokeMethod<void>(
        ChannelConstants.methodSyncNativeConfig,
        {
          'trackedApps':
              trackedApps.map((app) => app.toNativeConfigMap()).toList(),
          'settings': settings.toNativeConfigMap(),
        },
      );
    } on MissingPluginException {
      // Ignore in widget tests / unsupported desktop targets.
    }
  }

  Future<LiveTrackingState> getLiveTrackingState() async {
    try {
      final result = await _methodChannel.invokeMapMethod<dynamic, dynamic>(
        ChannelConstants.methodGetLiveTrackingState,
      );
      if (result == null) return const LiveTrackingState.idle();
      return LiveTrackingState.fromChannelMap(result);
    } on MissingPluginException {
      return const LiveTrackingState.idle();
    }
  }

  Future<bool> exportBackupJson({
    required String fileName,
    required String jsonContent,
  }) async {
    final result = await _methodChannel.invokeMethod<bool>(
      ChannelConstants.methodExportBackupJson,
      {
        'fileName': fileName,
        'jsonContent': jsonContent,
      },
    );
    return result ?? false;
  }

  Future<String?> importBackupJson() async {
    return _methodChannel.invokeMethod<String>(
      ChannelConstants.methodImportBackupJson,
    );
  }
}
