class TrackedApp {
  const TrackedApp({
    required this.id,
    required this.packageName,
    required this.appName,
    required this.dailyLimitSeconds,
    required this.weeklyLimitSeconds,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
    this.isSynced = false,
    this.deletedAt,
  });

  final String id;
  final String packageName;
  final String appName;
  final int dailyLimitSeconds;
  final int weeklyLimitSeconds;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isSynced;
  final DateTime? deletedAt;

  bool get isDeleted => deletedAt != null;

  TrackedApp copyWith({
    String? id,
    String? packageName,
    String? appName,
    int? dailyLimitSeconds,
    int? weeklyLimitSeconds,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isSynced,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
  }) {
    return TrackedApp(
      id: id ?? this.id,
      packageName: packageName ?? this.packageName,
      appName: appName ?? this.appName,
      dailyLimitSeconds: dailyLimitSeconds ?? this.dailyLimitSeconds,
      weeklyLimitSeconds: weeklyLimitSeconds ?? this.weeklyLimitSeconds,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isSynced: isSynced ?? this.isSynced,
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
    );
  }

  Map<String, Object?> toDbMap() {
    return {
      'id': id,
      'package_name': packageName,
      'app_name': appName,
      'daily_limit_seconds': dailyLimitSeconds,
      'weekly_limit_seconds': weeklyLimitSeconds,
      'is_active': isActive ? 1 : 0,
      'created_at': createdAt.toUtc().toIso8601String(),
      'updated_at': updatedAt.toUtc().toIso8601String(),
      'is_synced': isSynced ? 1 : 0,
      'deleted_at': deletedAt?.toUtc().toIso8601String(),
    };
  }

  factory TrackedApp.fromDbMap(Map<String, Object?> map) {
    final deletedRaw = map['deleted_at'] as String?;
    return TrackedApp(
      id: map['id']! as String,
      packageName: map['package_name']! as String,
      appName: map['app_name']! as String,
      dailyLimitSeconds: (map['daily_limit_seconds']! as num).toInt(),
      weeklyLimitSeconds: (map['weekly_limit_seconds']! as num).toInt(),
      isActive: ((map['is_active'] as num?)?.toInt() ?? 1) == 1,
      createdAt: DateTime.parse(map['created_at']! as String).toUtc(),
      updatedAt: DateTime.parse(map['updated_at']! as String).toUtc(),
      isSynced: ((map['is_synced'] as num?)?.toInt() ?? 0) == 1,
      deletedAt: deletedRaw != null ? DateTime.parse(deletedRaw).toUtc() : null,
    );
  }

  Map<String, dynamic> toJson() => toDbMap();

  factory TrackedApp.fromJson(Map<String, dynamic> json) =>
      TrackedApp.fromDbMap(json);

  Map<String, dynamic> toNativeConfigMap() {
    return {
      'packageName': packageName,
      'appName': appName,
      'dailyLimitSeconds': dailyLimitSeconds,
      'weeklyLimitSeconds': weeklyLimitSeconds,
      'isActive': isActive,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TrackedApp &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          packageName == other.packageName &&
          appName == other.appName &&
          dailyLimitSeconds == other.dailyLimitSeconds &&
          weeklyLimitSeconds == other.weeklyLimitSeconds &&
          isActive == other.isActive &&
          createdAt == other.createdAt &&
          updatedAt == other.updatedAt &&
          isSynced == other.isSynced &&
          deletedAt == other.deletedAt;

  @override
  int get hashCode => Object.hash(
        id,
        packageName,
        appName,
        dailyLimitSeconds,
        weeklyLimitSeconds,
        isActive,
        createdAt,
        updatedAt,
        isSynced,
        deletedAt,
      );
}
