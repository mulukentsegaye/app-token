import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../../core/constants/app_constants.dart';

class TokenGuardDatabase {
  TokenGuardDatabase({
    this.databaseFactory,
    this.overridePath,
  });

  final DatabaseFactory? databaseFactory;
  final String? overridePath;
  Database? _database;

  Future<Database> get database async {
    final existing = _database;
    if (existing != null && existing.isOpen) {
      return existing;
    }
    final opened = await _open();
    _database = opened;
    return opened;
  }

  Future<Database> _open() async {
    final dbPath = overridePath ??
        p.join(await getDatabasesPath(), AppConstants.databaseName);

    final openFn = databaseFactory != null
        ? databaseFactory!.openDatabase
        : openDatabase;

    return openFn(
      dbPath,
      options: OpenDatabaseOptions(
        version: AppConstants.databaseVersion,
        onConfigure: _onConfigure,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
  }

  Future<void> _onConfigure(Database db) async {
    await db.rawQuery('PRAGMA busy_timeout = 5000');
    await db.rawQuery('PRAGMA journal_mode = WAL');
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS tracked_apps (
        id TEXT PRIMARY KEY,
        package_name TEXT NOT NULL UNIQUE,
        app_name TEXT NOT NULL,
        daily_limit_seconds INTEGER NOT NULL,
        weekly_limit_seconds INTEGER NOT NULL,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        is_synced INTEGER NOT NULL DEFAULT 0,
        deleted_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS usage_sessions (
        id TEXT PRIMARY KEY,
        package_name TEXT NOT NULL,
        started_at TEXT NOT NULL,
        ended_at TEXT NOT NULL,
        duration_seconds INTEGER NOT NULL,
        local_date TEXT NOT NULL,
        week_key TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        is_synced INTEGER NOT NULL DEFAULT 0,
        deleted_at TEXT
      )
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_usage_sessions_pkg_date
      ON usage_sessions (package_name, local_date)
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_usage_sessions_pkg_week
      ON usage_sessions (package_name, week_key)
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_usage_sessions_date
      ON usage_sessions (local_date)
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_settings (
        id TEXT PRIMARY KEY,
        setting_key TEXT NOT NULL UNIQUE,
        setting_value TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        is_synced INTEGER NOT NULL DEFAULT 0,
        deleted_at TEXT
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // Incremental non-destructive migration hooks so APK updates never wipe
    // historical user budgets or session logs.
    if (oldVersion < 1) {
      await _onCreate(db, newVersion);
    }
    // Future migrations:
    // if (oldVersion < 2) { ... }
  }

  Future<void> close() async {
    final db = _database;
    _database = null;
    if (db != null && db.isOpen) {
      await db.close();
    }
  }
}
