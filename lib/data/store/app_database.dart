import 'package:sqflite/sqflite.dart';

/// The app's SQL database.
///
/// Replaces the previous one-JSON-file-per-key store. The trigger was a real
/// bug: accounts didn't survive a restart. Two reasons, both fixed here —
/// the web build silently fell back to an in-memory store, and even on device
/// a document store gave us no integrity guarantees, so a half-written
/// credentials file could orphan a profile.
///
/// Schema is deliberately small and relational:
///
///   accounts  one row per sign-up; email is UNIQUE, which is what makes
///             duplicate registration impossible rather than merely unlikely
///   profiles  one row per account: language, level, avatar, settings
///   progress  one row per account: the game state document
///   session   at most one row, naming the signed-in account
///
/// Language and avatar get real columns rather than being buried in a JSON
/// blob, because they're the two things most likely to be queried or migrated
/// later.
class AppDatabase {
  /// [dbFactory] and [dbPath] are test seams: they point at an in-memory
  /// database via the FFI factory. Production passes neither and gets the
  /// platform's own sqflite on the default database path.
  AppDatabase({this.dbFactory, this.dbPath});

  final DatabaseFactory? dbFactory;
  final String? dbPath;

  Database? _db;

  /// 2 added `conversation_logs`, 3 `accounts.cloud_uid`.
  static const int _version = 3;
  static const String defaultName = 'voxel_lingo.db';

  Database get db {
    final database = _db;
    if (database == null) {
      throw StateError('AppDatabase.open() has not been awaited.');
    }
    return database;
  }

  bool get isOpen => _db != null;

  Future<void> open() async {
    if (_db != null) return;
    final factory = dbFactory ?? databaseFactory;
    final path = dbPath ?? '${await factory.getDatabasesPath()}/$defaultName';

    _db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: _version,
        onConfigure: (db) async {
          // Off by default in SQLite; without it the ON DELETE CASCADE rules
          // below are silently ignored.
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: _createSchema,
        onUpgrade: _upgrade,
      ),
    );
  }

  Future<void> _createSchema(Database db, int version) async {
    await db.execute('''
      CREATE TABLE accounts (
        user_id     TEXT PRIMARY KEY,
        email       TEXT NOT NULL UNIQUE COLLATE NOCASE,
        password_salt TEXT NOT NULL,
        password_hash TEXT NOT NULL,
        provider    TEXT NOT NULL,
        created_at  TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE profiles (
        user_id         TEXT PRIMARY KEY
                        REFERENCES accounts(user_id) ON DELETE CASCADE,
        display_name    TEXT NOT NULL,
        language        TEXT NOT NULL,
        level           TEXT NOT NULL,
        avatar_json     TEXT NOT NULL,
        settings_json   TEXT NOT NULL,
        placement_taken INTEGER NOT NULL DEFAULT 0,
        intro_completed INTEGER NOT NULL DEFAULT 0,
        avatar_chosen   INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE progress (
        user_id       TEXT PRIMARY KEY
                      REFERENCES accounts(user_id) ON DELETE CASCADE,
        progress_json TEXT NOT NULL
      )
    ''');

    await _createConversationLogs(db);
    await _addCloudUid(db);

    // Single-row table. The CHECK keeps it that way.
    await db.execute('''
      CREATE TABLE session (
        id      INTEGER PRIMARY KEY CHECK (id = 1),
        user_id TEXT NOT NULL REFERENCES accounts(user_id) ON DELETE CASCADE
      )
    ''');
  }

  /// Transcripts of finished conversations, so they can be read back.
  Future<void> _createConversationLogs(Database db) async {
    await db.execute('''
      CREATE TABLE conversation_logs (
        user_id         TEXT NOT NULL
                        REFERENCES accounts(user_id) ON DELETE CASCADE,
        station_id      TEXT NOT NULL,
        transcript_json TEXT NOT NULL,
        accuracy        REAL NOT NULL,
        completed_at    TEXT NOT NULL,
        PRIMARY KEY (user_id, station_id)
      )
    ''');
  }

  /// Existing installs keep their accounts and progress; they just gain
  /// what's new. Dropping and recreating would sign everyone out.
  Future<void> _upgrade(Database db, int from, int to) async {
    if (from < 2) await _createConversationLogs(db);
    if (from < 3) await _addCloudUid(db);
  }

  /// Which Google account, if any, an account is saved online under. An index
  /// rather than a UNIQUE column because SQLite can't add one of those later.
  Future<void> _addCloudUid(Database db) async {
    await db.execute('ALTER TABLE accounts ADD COLUMN cloud_uid TEXT');
    await db.execute(
      'CREATE UNIQUE INDEX accounts_cloud_uid ON accounts(cloud_uid)',
    );
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}
