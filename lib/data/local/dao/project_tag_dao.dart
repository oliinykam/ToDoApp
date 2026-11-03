import 'package:sqflite/sqflite.dart';
import '../database/local_database.dart';

typedef ProjectRow = Map<String, dynamic>;
typedef TagRow = Map<String, dynamic>;

// ─── ProjectDao ──────────────────────────────────────────────────────────────

/// DAO for the [projects] table (task categories).
class ProjectDao {
  final LocalDatabase _db;

  ProjectDao({LocalDatabase? db}) : _db = db ?? LocalDatabase.instance;

  Future<Database> get _database => _db.database;

  Future<void> insertProject(ProjectRow project) async {
    final db = await _database;
    await db.insert('projects', project,
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> updateProject(ProjectRow project) async {
    final db = await _database;
    await db.update(
      'projects',
      project,
      where: 'project_id = ?',
      whereArgs: [project['project_id']],
    );
  }

  Future<void> deleteProject(String projectId, {String? userId}) async {
    final db = await _database;
    if (userId != null && !userId.startsWith('guest-')) {
      await recordPendingDeletion(projectId, userId);
    }
    // Tasks with this project_id get SET NULL via FK policy.
    await db.delete('projects',
        where: 'project_id = ?', whereArgs: [projectId]);
  }

  /// Record a project deletion in [pending_project_deletions] to ensure cloud sync removes it.
  Future<void> recordPendingDeletion(String projectId, String userId) async {
    final db = await _database;
    await db.insert(
      'pending_project_deletions',
      {
        'project_id': projectId,
        'user_id': userId,
        'deleted_at': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Get all pending deletion project IDs for a user.
  Future<List<String>> getPendingDeletions(String userId) async {
    final db = await _database;
    final results = await db.query(
      'pending_project_deletions',
      columns: ['project_id'],
      where: 'user_id = ?',
      whereArgs: [userId],
    );
    return results.map((r) => r['project_id'] as String).toList();
  }

  /// Remove a project from [pending_project_deletions].
  Future<void> removePendingDeletion(String projectId) async {
    final db = await _database;
    await db.delete(
      'pending_project_deletions',
      where: 'project_id = ?',
      whereArgs: [projectId],
    );
  }

  /// Check whether a project is pending deletion.
  Future<bool> isPendingDeletion(String projectId) async {
    final db = await _database;
    final results = await db.query(
      'pending_project_deletions',
      columns: ['project_id'],
      where: 'project_id = ?',
      whereArgs: [projectId],
      limit: 1,
    );
    return results.isNotEmpty;
  }

  /// Migrates user projects to [toUserId]. Duplicate project IDs are preserved for toUserId.
  Future<void> reassignProjectsUser({
    required String fromUserId,
    required String toUserId,
  }) async {
    final db = await _database;
    await db.rawUpdate('''
      UPDATE OR IGNORE projects 
      SET user_id = ? 
      WHERE user_id = ?
    ''', [toUserId, fromUserId]);
    await db.delete('projects', where: 'user_id = ?', whereArgs: [fromUserId]);
  }

  Future<List<ProjectRow>> getProjectsForUser(String userId) async {
    final db = await _database;
    return db.query('projects',
        where: 'user_id = ?',
        whereArgs: [userId],
        orderBy: 'is_default DESC, name ASC');
  }

  Future<ProjectRow?> getProjectById(String projectId) async {
    final db = await _database;
    final rows = await db.query('projects',
        where: 'project_id = ?', whereArgs: [projectId], limit: 1);
    return rows.isEmpty ? null : rows.first;
  }
}

// ─── TagDao ──────────────────────────────────────────────────────────────────

/// DAO for the [tags] and [task_tags] tables.
class TagDao {
  final LocalDatabase _db;

  TagDao({LocalDatabase? db}) : _db = db ?? LocalDatabase.instance;

  Future<Database> get _database => _db.database;

  Future<void> insertTag(TagRow tag) async {
    final db = await _database;
    await db.insert('tags', tag,
        conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<void> deleteTag(String tagId) async {
    final db = await _database;
    // task_tags rows cascade-deleted automatically.
    await db.delete('tags', where: 'tag_id = ?', whereArgs: [tagId]);
  }

  /// Migrates user tags to [toUserId].
  Future<void> reassignTagsUser({
    required String fromUserId,
    required String toUserId,
  }) async {
    final db = await _database;
    await db.rawUpdate('''
      UPDATE OR IGNORE tags 
      SET user_id = ? 
      WHERE user_id = ?
    ''', [toUserId, fromUserId]);
    await db.delete('tags', where: 'user_id = ?', whereArgs: [fromUserId]);
  }

  Future<List<TagRow>> getTagsForUser(String userId) async {
    final db = await _database;
    return db.query('tags',
        where: 'user_id = ?', whereArgs: [userId], orderBy: 'name ASC');
  }

  Future<List<TagRow>> getTagsForTask(String taskId) async {
    final db = await _database;
    return db.rawQuery(
      '''
      SELECT tg.*
      FROM tags tg
      JOIN task_tags tt ON tg.tag_id = tt.tag_id
      WHERE tt.task_id = ?
      ORDER BY tg.name ASC
      ''',
      [taskId],
    );
  }

  Future<void> addTagToTask(String taskId, String tagId) async {
    final db = await _database;
    await db.insert(
      'task_tags',
      {'task_id': taskId, 'tag_id': tagId},
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<void> removeTagFromTask(String taskId, String tagId) async {
    final db = await _database;
    await db.delete('task_tags',
        where: 'task_id = ? AND tag_id = ?', whereArgs: [taskId, tagId]);
  }

  Future<void> setTagsForTask(String taskId, List<String> tagIds) async {
    final db = await _database;
    final batch = db.batch();
    batch.delete('task_tags', where: 'task_id = ?', whereArgs: [taskId]);
    for (final tid in tagIds) {
      batch.insert(
        'task_tags',
        {'task_id': taskId, 'tag_id': tid},
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    await batch.commit(noResult: true);
  }
}
