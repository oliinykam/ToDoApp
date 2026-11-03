import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

/// Singleton wrapper around the local SQLite database.
///
/// Schema version history:
///   v1 – initial 7-table 3NF schema (Lab №5 DDL)
///   v2 – adds [is_pinned] to [tasks] (Improvement P1)
///   v3 – adds [recurrence_rule] to [tasks] (future)
class LocalDatabase {
  static const _dbName = 'todo_app.db';
  static const _dbVersion = 2;

  LocalDatabase._();
  static final LocalDatabase instance = LocalDatabase._();

  Database? _db;

  @visibleForTesting
  static LocalDatabase createForTesting(Database db) {
    final localDb = LocalDatabase._();
    localDb._db = db;
    return localDb;
  }

  @visibleForTesting
  static Future<void> createSchema(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
    final instance = LocalDatabase._();
    await instance._createV1(db);
    await instance._migrateV1toV2(db);
  }

  Future<Database> get database async {
    _db ??= await _openDatabase();
    return _db!;
  }

  Future<Database> _openDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, _dbName);

    return openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      onOpen: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
        await db.execute('''
          CREATE TABLE IF NOT EXISTS pending_deletions (
            task_id    TEXT PRIMARY KEY,
            user_id    TEXT NOT NULL,
            deleted_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE IF NOT EXISTS pending_project_deletions (
            project_id TEXT PRIMARY KEY,
            user_id    TEXT NOT NULL,
            deleted_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE IF NOT EXISTS app_metadata (
            key   TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )
        ''');
      },
    );
  }

  // ─── Schema creation (v1) ──────────────────────────────────────────────────

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('PRAGMA foreign_keys = ON');
    await _createV1(db);
    if (version >= 2) await _migrateV1toV2(db);
  }

  Future<void> _createV1(Database db) async {
    // 1. Users
    await db.execute('''
      CREATE TABLE users (
        user_id     TEXT PRIMARY KEY,
        email       TEXT NOT NULL UNIQUE,
        password_hash TEXT,
        full_name   TEXT NOT NULL,
        avatar_url  TEXT,
        created_at  TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
        updated_at  TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    // 2. Projects / Categories
    await db.execute('''
      CREATE TABLE projects (
        project_id  TEXT PRIMARY KEY,
        user_id     TEXT NOT NULL,
        name        TEXT NOT NULL,
        color_hex   TEXT NOT NULL DEFAULT '#2563EB',
        icon_name   TEXT NOT NULL DEFAULT 'folder',
        is_default  INTEGER NOT NULL DEFAULT 0,
        created_at  TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
        updated_at  TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE
      )
    ''');

    // 3. Tasks (core entity)
    await db.execute('''
      CREATE TABLE tasks (
        task_id       TEXT PRIMARY KEY,
        user_id       TEXT NOT NULL,
        project_id    TEXT,
        title         TEXT NOT NULL,
        description   TEXT,
        priority      TEXT NOT NULL DEFAULT 'medium'
                        CHECK (priority IN ('low','medium','high','critical')),
        status        TEXT NOT NULL DEFAULT 'todo'
                        CHECK (status IN ('todo','in_progress','completed','archived')),
        due_date      TEXT,
        completed_at  TEXT,
        sync_status   TEXT NOT NULL DEFAULT 'synced'
                        CHECK (sync_status IN ('pending','synced','conflict')),
        created_at    TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
        updated_at    TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (user_id)    REFERENCES users(user_id)       ON DELETE CASCADE,
        FOREIGN KEY (project_id) REFERENCES projects(project_id) ON DELETE SET NULL
      )
    ''');

    // 4. Subtasks (checklist items)
    await db.execute('''
      CREATE TABLE subtasks (
        subtask_id   TEXT PRIMARY KEY,
        task_id      TEXT NOT NULL,
        title        TEXT NOT NULL,
        is_completed INTEGER NOT NULL DEFAULT 0,
        order_index  INTEGER NOT NULL DEFAULT 0,
        created_at   TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
        updated_at   TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (task_id) REFERENCES tasks(task_id) ON DELETE CASCADE
      )
    ''');

    // 5. Reminders
    await db.execute('''
      CREATE TABLE reminders (
        reminder_id  TEXT PRIMARY KEY,
        task_id      TEXT NOT NULL,
        remind_at    TEXT NOT NULL,
        type         TEXT NOT NULL
                       CHECK (type IN
                         ('15_min_before','1_hour_before','24_hours_before','custom')),
        is_triggered INTEGER NOT NULL DEFAULT 0,
        created_at   TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (task_id) REFERENCES tasks(task_id) ON DELETE CASCADE
      )
    ''');

    // 6. Tags
    await db.execute('''
      CREATE TABLE tags (
        tag_id    TEXT PRIMARY KEY,
        user_id   TEXT NOT NULL,
        name      TEXT NOT NULL,
        color_hex TEXT NOT NULL DEFAULT '#64748B',
        FOREIGN KEY (user_id) REFERENCES users(user_id) ON DELETE CASCADE,
        UNIQUE (user_id, name)
      )
    ''');

    // 7. Task↔Tag M:N junction
    await db.execute('''
      CREATE TABLE task_tags (
        task_id TEXT NOT NULL,
        tag_id  TEXT NOT NULL,
        PRIMARY KEY (task_id, tag_id),
        FOREIGN KEY (task_id) REFERENCES tasks(task_id) ON DELETE CASCADE,
        FOREIGN KEY (tag_id)  REFERENCES tags(tag_id)   ON DELETE CASCADE
      )
    ''');

    // 8. Offline deletions queue
    await db.execute('''
      CREATE TABLE IF NOT EXISTS pending_deletions (
        task_id    TEXT PRIMARY KEY,
        user_id    TEXT NOT NULL,
        deleted_at TEXT NOT NULL
      )
    ''');

    // 8b. Offline project deletions queue
    await db.execute('''
      CREATE TABLE IF NOT EXISTS pending_project_deletions (
        project_id TEXT PRIMARY KEY,
        user_id    TEXT NOT NULL,
        deleted_at TEXT NOT NULL
      )
    ''');

    // 9. Application metadata & seeding state
    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_metadata (
        key   TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    // B-Tree indexes (target: queries < 15 ms)
    await db.execute(
        'CREATE INDEX idx_tasks_user_status ON tasks(user_id, status)');
    await db.execute(
        'CREATE INDEX idx_tasks_due_date ON tasks(due_date)');
    await db.execute(
        'CREATE INDEX idx_subtasks_task ON subtasks(task_id)');
    await db.execute(
        'CREATE INDEX idx_reminders_remind_at ON reminders(remind_at)');
  }

  // ─── Migrations ───────────────────────────────────────────────────────────

  Future<void> _onUpgrade(Database db, int oldV, int newV) async {
    await db.execute('PRAGMA foreign_keys = ON');
    if (oldV < 2) await _migrateV1toV2(db);
    // if (oldV < 3) await _migrateV2toV3(db);
  }

  /// v1 → v2: add [is_pinned] column to tasks (Improvement P1).
  Future<void> _migrateV1toV2(Database db) async {
    await db.execute(
      'ALTER TABLE tasks ADD COLUMN is_pinned INTEGER NOT NULL DEFAULT 0',
    );
    await db.execute(
      'CREATE INDEX idx_tasks_pinned ON tasks(user_id, is_pinned, status)',
    );
  }

  // v2 → v3 (future): add recurrence_rule
  // Future<void> _migrateV2toV3(Database db) async {
  //   await db.execute(
  //     'ALTER TABLE tasks ADD COLUMN recurrence_rule TEXT',
  //   );
  // }

  /// Close the database connection (for testing).
  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}
