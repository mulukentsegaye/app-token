import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/models/installed_app_info.dart';
import 'repository_providers.dart';

final installedAppsProvider = FutureProvider<List<InstalledAppInfo>>((ref) async {
  final service = ref.watch(nativeTrackerServiceProvider);
  return service.getInstalledApps();
});

final installedAppIconsMapProvider = Provider<Map<String, Uint8List?>>((ref) {
  final appsAsync = ref.watch(installedAppsProvider);
  return appsAsync.maybeWhen(
    data: (apps) => {
      for (final app in apps) app.packageName: app.iconBytes,
    },
    orElse: () => const {},
  );
});
