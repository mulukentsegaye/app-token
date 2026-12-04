class UsageSession {
  const UsageSession({
    required this.id,
    required this.packageName,
    required this.startedAt,
    required this.endedAt,
    required this.durationSeconds,
    required this.localDate,
    required this.weekKey,
    required this.createdAt,
    required this.updatedAt,
    this.isSynced = false,
    this.deletedAt,
  });

  final String id;
  final String packageName;
  final DateTime startedAt;
  final DateTime endedAt;
  final int durationSeconds;
  final String localDate;
  final String weekKey;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isSynced;
  final DateTime? deletedAt;

  Map<String, Object?> toDbMap() {
    return {
      'id': id,
      'package_name': packageName,
      'started_at': startedAt.toUtc().toIso8601String(),
      'ended_at': endedAt.toUtc().toIso8601String(),
      'duration_seconds': durationSeconds,
      'local_date': localDate,
      'week_key': weekKey,
      'created_at': createdAt.toUtc().toIso8601String(),
      'updated_at': updatedAt.toUtc().toIso8601String(),
      'is_synced': isSynced ? 1 : 0,
      'deleted_at': deletedAt?.toUtc().toIso8601String(),
    };
  }

  factory UsageSession.fromDbMap(Map<String, Object?> map) {
    final deletedRaw = map['deleted_at'] as String?;
    return UsageSession(
      id: map['id']! as String,
      packageName: map['package_name']! as String,
      startedAt: DateTime.parse(map['started_at']! as String).toUtc(),
      endedAt: DateTime.parse(map['ended_at']! as String).toUtc(),
      durationSeconds: (map['duration_seconds']! as num).toInt(),
      localDate: map['local_date']! as String,
      weekKey: map['week_key']! as String,
      createdAt: DateTime.parse(map['created_at']! as String).toUtc(),
      updatedAt: DateTime.parse(map['updated_at']! as String).toUtc(),
      isSynced: ((map['is_synced'] as num?)?.toInt() ?? 0) == 1,
      deletedAt: deletedRaw != null ? DateTime.parse(deletedRaw).toUtc() : null,
    );
  }

  Map<String, dynamic> toJson() => toDbMap();

  factory UsageSession.fromJson(Map<String, dynamic> json) =>
      UsageSession.fromDbMap(json);
}
