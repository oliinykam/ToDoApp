import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';
import '../database/local_database.dart';
import '../database/db_extensions.dart';

/// Data-transfer map returned by Firestore / SQLite for a task row.
typedef TaskRow = Map<String, dynamic>;

/// DAO responsible for all CRUD operations on the [tasks] table.
///
/// Implements the SSOT pattern: the UI always reads from SQLite,
/// never directly from Firestore. Sync status tracks cloud replication state.
class TaskDao {
  final LocalDatabase _db;

  TaskDao({LocalDatabase? db}) : _db = db ?? LocalDatabase.instance;

  Future<Database> get _database => _db.database;

  // ─── Write ───────────────────────────────────────────────────────────────

  /// Insert a new task row. Caller is responsible for generating [task_id] (UUID v4).
  Future<void> insertTask(TaskRow task) async {
    final db = await _database;
    await db.insert(
      'tasks',
      _toDbRow(task),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Update an existing task. Sets [updated_at] to now (UTC).
  Future<void> updateTask(TaskRow task) async {
    final db = await _database;
    final row = _toDbRow(task)
      ..['updated_at'] = DateTime.now().toUtcIso();
    await db.update(
      'tasks',
      row,
      where: 'task_id = ?',
      whereArgs: [task['task_id']],
    );
  }

  /// Soft-update only the [sync_status] column (e.g. after successful cloud sync).
  Future<void> updateSyncStatus(String taskId, String syncStatus) async {
    final db = await _database;
    await db.update(
      'tasks',
      {'sync_status': syncStatus, 'updated_at': DateTime.now().toUtcIso()},
      where: 'task_id = ?',
      whereArgs: [taskId],
    );
  }

  /// Record a task deletion in [pending_deletions] to ensure cloud sync removes it.
  Future<void> recordPendingDeletion(String taskId, String userId) async {
    final db = await _database;
    await db.insert(
      'pending_deletions',
      {
        'task_id': taskId,
        'user_id': userId,
        'deleted_at': DateTime.now().toUtcIso(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Get all pending deletion task IDs for a user.
  Future<List<String>> getPendingDeletions(String userId) async {
    final db = await _database;
    final results = await db.query(
      'pending_deletions',
      columns: ['task_id'],
      where: 'user_id = ?',
      whereArgs: [userId],
    );
    return results.map((r) => r['task_id'] as String).toList();
  }

  /// Remove a task from [pending_deletions] after successful cloud deletion or undo.
  Future<void> removePendingDeletion(String taskId) async {
    final db = await _database;
    await db.delete(
      'pending_deletions',
      where: 'task_id = ?',
      whereArgs: [taskId],
    );
  }

  /// Check whether a task is pending deletion.
  Future<bool> isPendingDeletion(String taskId) async {
    final db = await _database;
    final results = await db.query(
      'pending_deletions',
      columns: ['task_id'],
      where: 'task_id = ?',
      whereArgs: [taskId],
      limit: 1,
    );
    return results.isNotEmpty;
  }

  /// Hard-delete a task (CASCADE removes subtasks & reminders automatically).
  Future<void> deleteTask(String taskId, {String? userId}) async {
    final db = await _database;
    if (userId != null && !userId.startsWith('guest-')) {
      await recordPendingDeletion(taskId, userId);
    }
    await db.delete('tasks', where: 'task_id = ?', whereArgs: [taskId]);
  }

  /// Hard-delete all tasks belonging to [userId] on logout or account wipe.
  Future<void> deleteAllTasksForUser(String userId) async {
    final db = await _database;
    await db.delete('tasks', where: 'user_id = ?', whereArgs: [userId]);
  }

  /// Migrates tasks from [fromUserId] to [toUserId].
  /// Colliding task IDs are reassigned to fresh UUIDs to prevent data loss.
  Future<void> reassignTasksUser({
    required String fromUserId,
    required String toUserId,
  }) async {
    final db = await _database;
    final now = DateTime.now().toUtcIso();

    // 1. Resolve task_id collisions between fromUserId and toUserId
    final collidingTasks = await db.rawQuery('''
      SELECT t1.task_id FROM tasks t1
      JOIN tasks t2 ON t1.task_id = t2.task_id
      WHERE t1.user_id = ? AND t2.user_id = ?
    ''', [fromUserId, toUserId]);

    const uuid = Uuid();
    for (final row in collidingTasks) {
      final oldId = row['task_id'] as String;
      final newId = uuid.v4();
      await db.rawUpdate(
        'UPDATE tasks SET task_id = ? WHERE task_id = ? AND user_id = ?',
        [newId, oldId, fromUserId],
      );
      await db.rawUpdate(
        'UPDATE subtasks SET task_id = ? WHERE task_id = ?',
        [newId, oldId],
      );
      await db.rawUpdate(
        'UPDATE reminders SET task_id = ? WHERE task_id = ?',
        [newId, oldId],
      );
      await db.rawUpdate(
        'UPDATE task_tags SET task_id = ? WHERE task_id = ?',
        [newId, oldId],
      );
    }

    // 2. Safely migrate all tasks and mark pending cloud sync
    await db.rawUpdate('''
      UPDATE tasks 
      SET user_id = ?, sync_status = 'pending', updated_at = ?
      WHERE user_id = ?
    ''', [toUserId, now, fromUserId]);
  }

  // ─── Read ─────────────────────────────────────────────────────────────────

  /// Returns all non-archived tasks for [userId].
  Future<List<TaskRow>> getActiveTasks(String userId) async {
    final db = await _database;
    return db.query(
      'tasks',
      where: "user_id = ? AND status != 'archived'",
      whereArgs: [userId],
      orderBy: 'due_date ASC, created_at DESC',
    );
  }

  /// Returns tasks filtered by [status].
  Future<List<TaskRow>> getTasksByStatus(String userId, String status) async {
    final db = await _database;
    return db.query(
      'tasks',
      where: 'user_id = ? AND status = ?',
      whereArgs: [userId, status],
      orderBy: 'due_date ASC',
    );
  }

  /// Returns all pinned tasks for [userId] (Improvement P1).
  Future<List<TaskRow>> getPinnedTasks(String userId) async {
    final db = await _database;
    return db.query(
      'tasks',
      where: "user_id = ? AND is_pinned = 1 AND status != 'archived'",
      whereArgs: [userId],
      orderBy: 'updated_at DESC',
    );
  }

  /// Returns tasks whose [due_date] < now() and are not completed/archived.
  Future<List<TaskRow>> getOverdueTasks(String userId) async {
    final db = await _database;
    final now = DateTime.now().toUtcIso();
    return db.rawQuery(
      '''
      SELECT * FROM tasks
      WHERE user_id = ?
        AND due_date IS NOT NULL
        AND due_date < ?
        AND status NOT IN ('completed','archived')
      ORDER BY due_date ASC
      ''',
      [userId, now],
    );
  }

  /// Returns tasks with [sync_status = 'pending'] — queue for cloud sync.
  Future<List<TaskRow>> getPendingSyncTasks(String userId) async {
    final db = await _database;
    return db.query(
      'tasks',
      where: "user_id = ? AND sync_status = 'pending'",
      whereArgs: [userId],
      orderBy: 'updated_at ASC',
    );
  }

  /// Returns a single task by [taskId], or null if not found.
  Future<TaskRow?> getTaskById(String taskId) async {
    final db = await _database;
    final rows = await db.query(
      'tasks',
      where: 'task_id = ?',
      whereArgs: [taskId],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  /// Full-text search across [title] and [description].
  Future<List<TaskRow>> searchTasks(String userId, String query) async {
    final db = await _database;
    final like = '%$query%';
    return db.query(
      'tasks',
      where: "user_id = ? AND (title LIKE ? OR description LIKE ?)",
      whereArgs: [userId, like, like],
      orderBy: 'updated_at DESC',
    );
  }

  // ─── Analytics queries ────────────────────────────────────────────────────

  /// Returns count of tasks grouped by status for [userId].
  Future<Map<String, int>> getStatusCounts(String userId) async {
    final db = await _database;
    final rows = await db.rawQuery(
      '''
      SELECT status, COUNT(*) AS cnt
      FROM tasks
      WHERE user_id = ?
      GROUP BY status
      ''',
      [userId],
    );
    return {for (final r in rows) r['status'] as String: r['cnt'] as int};
  }

  /// Returns daily completed-task counts for the last [days] days.
  /// Used to build the Activity Heatmap on ProfileScreen.
  Future<Map<String, int>> getDailyActivity(
      String userId, {int days = 365}) async {
    final db = await _database;
    final since = DateTime.now()
        .subtract(Duration(days: days))
        .toUtcIso();
    final rows = await db.rawQuery(
      '''
      SELECT DATE(completed_at) AS day, COUNT(*) AS cnt
      FROM tasks
      WHERE user_id = ?
        AND status = 'completed'
        AND completed_at IS NOT NULL
        AND completed_at >= ?
      GROUP BY DATE(completed_at)
      ORDER BY day ASC
      ''',
      [userId, since],
    );
    return {for (final r in rows) r['day'] as String: r['cnt'] as int};
  }

  // ─── Helpers ──────────────────────────────────────────────────────────────

  /// Normalise a task map before writing to SQLite:
  /// converts [DateTime] fields to UTC ISO strings and booleans to 0/1.
  Map<String, dynamic> _toDbRow(TaskRow task) {
    final row = Map<String, dynamic>.from(task);
    _maybeConvertDate(row, 'due_date');
    _maybeConvertDate(row, 'completed_at');
    _maybeConvertDate(row, 'created_at');
    _maybeConvertDate(row, 'updated_at');
    if (row['is_pinned'] is bool) {
      row['is_pinned'] = (row['is_pinned'] as bool) ? 1 : 0;
    }
    return row;
  }

  void _maybeConvertDate(Map<String, dynamic> row, String key) {
    if (row[key] is DateTime) {
      row[key] = (row[key] as DateTime).toUtcIso();
    }
  }
}
