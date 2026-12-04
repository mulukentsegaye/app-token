import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/database/token_guard_database.dart';
import '../../data/repositories/local_token_repository.dart';
import '../../data/services/native_tracker_service.dart';
import '../../domain/repositories/token_repository.dart';

final tokenGuardDatabaseProvider = Provider<TokenGuardDatabase>((ref) {
  final db = TokenGuardDatabase();
  ref.onDispose(() {
    db.close();
  });
  return db;
});

final tokenRepositoryProvider = Provider<TokenRepository>((ref) {
  final db = ref.watch(tokenGuardDatabaseProvider);
  return LocalTokenRepository(database: db);
});

final nativeTrackerServiceProvider = Provider<NativeTrackerService>((ref) {
  return NativeTrackerService();
});
