import 'package:sqflite/sqflite.dart';
import '../../database/local_database.dart';
import '../../database/db_extensions.dart';

typedef SubtaskRow = Map<String, dynamic>;

/// DAO for the [subtasks] table (checklist items).
class SubtaskDao {
  final LocalDatabase _db;

  SubtaskDao({LocalDatabase? db}) : _db = db ?? LocalDatabase.instance;

  Future<Database> get _database => _db.database;

  /// Insert a new subtask. [subtask_id] must be a client-generated UUID v4.
  Future<void> insertSubtask(SubtaskRow subtask) async {
    final db = await _database;
    await db.insert(
      'subtasks',
      _toDbRow(subtask),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Toggle the [is_completed] flag for a subtask.
  Future<void> toggleSubtask(String subtaskId, {required bool isCompleted}) async {
    final db = await _database;
    await db.update(
      'subtasks',
      {
        'is_completed': isCompleted ? 1 : 0,
        'updated_at': DateTime.now().toUtcIso(),
      },
      where: 'subtask_id = ?',
      whereArgs: [subtaskId],
    );
  }

  /// Update the [title] of a subtask.
  Future<void> updateSubtaskTitle(String subtaskId, String title) async {
    final db = await _database;
    await db.update(
      'subtasks',
      {'title': title, 'updated_at': DateTime.now().toUtcIso()},
      where: 'subtask_id = ?',
      whereArgs: [subtaskId],
    );
  }

  /// Reorder subtasks by updating [order_index] for each entry.
  Future<void> reorderSubtasks(List<SubtaskRow> ordered) async {
    final db = await _database;
    final batch = db.batch();
    for (var i = 0; i < ordered.length; i++) {
      batch.update(
        'subtasks',
        {'order_index': i, 'updated_at': DateTime.now().toUtcIso()},
        where: 'subtask_id = ?',
        whereArgs: [ordered[i]['subtask_id']],
      );
    }
    await batch.commit(noResult: true);
  }

  /// Delete a single subtask.
  Future<void> deleteSubtask(String subtaskId) async {
    final db = await _database;
    await db.delete('subtasks', where: 'subtask_id = ?', whereArgs: [subtaskId]);
  }

  /// Returns all subtasks for [taskId] ordered by [order_index].
  Future<List<SubtaskRow>> getSubtasksForTask(String taskId) async {
    final db = await _database;
    return db.query(
      'subtasks',
      where: 'task_id = ?',
      whereArgs: [taskId],
      orderBy: 'order_index ASC',
    );
  }

  Map<String, dynamic> _toDbRow(SubtaskRow row) {
    final r = Map<String, dynamic>.from(row);
    if (r['is_completed'] is bool) r['is_completed'] = (r['is_completed'] as bool) ? 1 : 0;
    if (r['created_at'] is DateTime) r['created_at'] = (r['created_at'] as DateTime).toUtcIso();
    if (r['updated_at'] is DateTime) r['updated_at'] = (r['updated_at'] as DateTime).toUtcIso();
    return r;
  }
}
