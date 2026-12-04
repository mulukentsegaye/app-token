import 'dart:convert';
import 'app_settings.dart';
import 'tracked_app.dart';
import 'usage_session.dart';

class BackupPayload {
  const BackupPayload({
    required this.schemaVersion,
    required this.exportedAt,
    required this.trackedApps,
    required this.usageSessions,
    required this.settings,
  });

  final int schemaVersion;
  final DateTime exportedAt;
  final List<TrackedApp> trackedApps;
  final List<UsageSession> usageSessions;
  final AppSettings settings;

  Map<String, dynamic> toJson() {
    return {
      'app': 'TokenGuard',
      'schema_version': schemaVersion,
      'exported_at': exportedAt.toUtc().toIso8601String(),
      'tracked_apps': trackedApps.map((e) => e.toJson()).toList(),
      'usage_sessions': usageSessions.map((e) => e.toJson()).toList(),
      'app_settings': settings.toKeyValueMap(),
    };
  }

  String toPrettyJson() => const JsonEncoder.withIndent('  ').convert(toJson());

  factory BackupPayload.fromJsonString(String jsonStr) {
    final decoded = jsonDecode(jsonStr);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Backup file must be a JSON object.');
    }

    final rawApps = decoded['tracked_apps'];
    final rawSessions = decoded['usage_sessions'];
    final rawSettings = decoded['app_settings'];

    if (rawApps is! List || rawSessions is! List) {
      throw const FormatException(
        'Backup missing tracked_apps or usage_sessions arrays.',
      );
    }

    final apps = rawApps
        .cast<Map<String, dynamic>>()
        .map(TrackedApp.fromJson)
        .toList();
    final sessions = rawSessions
        .cast<Map<String, dynamic>>()
        .map(UsageSession.fromJson)
        .toList();
    final settingsMap = rawSettings is Map
        ? rawSettings.map(
            (key, value) => MapEntry(key.toString(), value.toString()),
          )
        : <String, String>{};

    return BackupPayload(
      schemaVersion: (decoded['schema_version'] as num?)?.toInt() ?? 1,
      exportedAt: decoded['exported_at'] is String
          ? DateTime.parse(decoded['exported_at'] as String).toUtc()
          : DateTime.now().toUtc(),
      trackedApps: apps,
      usageSessions: sessions,
      settings: AppSettings.fromKeyValueMap(settingsMap),
    );
  }
}
