import 'dart:async';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../domain/mock/mock_data.dart';
import '../../domain/models/subtask_model.dart';
import '../../domain/models/tag_model.dart';
import '../../domain/models/task_model.dart';
import '../../domain/repositories/i_task_repository.dart';
import '../local/dao/project_tag_dao.dart';
import '../local/dao/reminder_dao.dart';
import '../local/dao/subtask_dao.dart';
import '../local/dao/task_dao.dart';
import '../local/dao/user_dao.dart';
import '../local/database/local_database.dart';

/// Concrete SSOT implementation of [ITaskRepository] backed by local SQLite.
///
/// Features:
/// - Single Source of Truth (SSOT): all reads come from SQLite cache (≤ 15 ms).
/// - Reactive Streams: [watchTasks] and [watchPinnedTasks] emit updates automatically.
/// - Full hydration: joins subtasks, tags, reminders, and project data.
/// - Offline mutations mark records with `sync_status = 'pending'` for cloud replication.
class TaskRepository implements ITaskRepository {
  final TaskDao _taskDao;
  final SubtaskDao _subtaskDao;
  final ReminderDao _reminderDao;
  final ProjectDao _projectDao;
  final TagDao _tagDao;
  final UserDao _userDao;

  final StreamController<List<TaskModel>> _tasksStreamController =
      StreamController<List<TaskModel>>.broadcast();
  final StreamController<List<TaskModel>> _pinnedStreamController =
      StreamController<List<TaskModel>>.broadcast();

  final Map<String, String> _lastUserIds = {};
  final Set<String> _ensuredUsers = {};
  final Map<String, Map<String, String?>> _projectCache = {};
  static const _uuid = Uuid();

  TaskRepository({
    TaskDao? taskDao,
    SubtaskDao? subtaskDao,
    ReminderDao? reminderDao,
    ProjectDao? projectDao,
    TagDao? tagDao,
    UserDao? userDao,
  })  : _taskDao = taskDao ?? TaskDao(),
        _subtaskDao = subtaskDao ?? SubtaskDao(),
        _reminderDao = reminderDao ?? ReminderDao(),
        _projectDao = projectDao ?? ProjectDao(),
        _tagDao = tagDao ?? TagDao(),
        _userDao = userDao ?? UserDao();

  // ─── Reactive streams ─────────────────────────────────────────────────────

  @override
  Stream<List<TaskModel>> watchTasks(String userId) {
    _lastUserIds['tasks'] = userId;
    // Emit initial cached data immediately asynchronously
    scheduleMicrotask(() => _refreshTasks(userId));
    return _tasksStreamController.stream;
  }

  @override
  Stream<List<TaskModel>> watchPinnedTasks(String userId) {
    _lastUserIds['pinned'] = userId;
    scheduleMicrotask(() => _refreshPinnedTasks(userId));
    return _pinnedStreamController.stream;
  }

  // ─── Read ─────────────────────────────────────────────────────────────────

  @override
  Future<TaskModel?> getTaskById(String taskId) async {
    final row = await _taskDao.getTaskById(taskId);
    if (row == null) return null;
    return _hydrateTask(row);
  }

  @override
  Future<List<TaskModel>> searchTasks(String userId, String query) async {
    final rows = await _taskDao.searchTasks(userId, query);
    return _hydrateAll(rows);
  }

  @override
  Future<List<TaskModel>> getPendingMutations(String userId) async {
    final rows = await _taskDao.getPendingSyncTasks(userId);
    return _hydrateAll(rows);
  }

  /// Get all active tasks as a one-shot Future.
  Future<List<TaskModel>> getActiveTasks(String userId) async {
    await _ensureSeeded(userId);
    final rows = await _taskDao.getActiveTasks(userId);
    return _hydrateAll(rows);
  }

  // ─── Write ────────────────────────────────────────────────────────────────

  @override
  Future<void> saveTask(
    TaskModel task, {
    String userId = 'u1',
    bool notify = true,
  }) async {
    await _taskDao.removePendingDeletion(task.id);
    await _ensureUser(userId);

    // 1. Ensure project exists if assigned
    if (task.projectId != null) {
      _projectCache[task.projectId!] = {
        'name': task.projectName,
        'color': task.projectColorHex,
      };
      await _projectDao.insertProject({
        'project_id': task.projectId!,
        'user_id': userId,
        'name': task.projectName ?? 'Проєкт',
        'color_hex': task.projectColorHex ?? '#2563EB',
        'icon_name': 'folder',
      });
    }

    // 2. Insert main task row
    await _taskDao.insertTask({
      'task_id': task.id,
      'user_id': userId,
      'project_id': task.projectId,
      'title': task.title,
      'description': task.description,
      'priority': task.priority,
      'status': task.status,
      'due_date': task.dueDate?.toIso8601String(),
      'completed_at': task.completedAt?.toIso8601String(),
      'is_pinned': task.isPinned ? 1 : 0,
      'sync_status': task.syncStatus,
      'created_at': task.createdAt.toIso8601String(),
      'updated_at': task.updatedAt.toIso8601String(),
    });

    // 3. Insert subtasks
    for (var i = 0; i < task.subtasks.length; i++) {
      final s = task.subtasks[i];
      await _subtaskDao.insertSubtask({
        'subtask_id': s.id.isEmpty ? _uuid.v4() : s.id,
        'task_id': task.id,
        'title': s.title,
        'is_completed': s.isCompleted ? 1 : 0,
        'order_index': s.orderIndex != 0 ? s.orderIndex : i,
      });
    }

    // 4. Save tags & M:N relations
    final tagIds = <String>[];
    for (final tag in task.tags) {
      await _tagDao.insertTag({
        'tag_id': tag.id,
        'user_id': userId,
        'name': tag.name,
        'color_hex': tag.colorHex,
      });
      tagIds.add(tag.id);
    }
    await _tagDao.setTagsForTask(task.id, tagIds);

    // 5. Save reminder
    if (task.reminderInterval != null && task.dueDate != null) {
      final remindAt = _calculateReminderTime(task.dueDate!, task.reminderInterval!);
      if (remindAt != null) {
        await _reminderDao.insertReminder({
          'reminder_id': _uuid.v4(),
          'task_id': task.id,
          'remind_at': remindAt.toIso8601String(),
          'type': task.reminderInterval!,
          'is_triggered': 0,
        });
      }
    }

    if (notify) {
      _notifySubscribers(userId);
    }
  }

  @override
  Future<void> updateTask(TaskModel task, {String userId = 'u1'}) async {
    await _taskDao.removePendingDeletion(task.id);
    await _ensureUser(userId);

    // 1. Update task row
    await _taskDao.updateTask({
      'task_id': task.id,
      'user_id': userId,
      'project_id': task.projectId,
      'title': task.title,
      'description': task.description,
      'priority': task.priority,
      'status': task.status,
      'due_date': task.dueDate?.toIso8601String(),
      'completed_at': task.completedAt?.toIso8601String(),
      'is_pinned': task.isPinned ? 1 : 0,
      'sync_status': task.syncStatus,
      'updated_at': DateTime.now().toIso8601String(),
    });

    // 2. Synchronise subtasks
    final existingSubtasks = await _subtaskDao.getSubtasksForTask(task.id);
    final existingIds = existingSubtasks.map((s) => s['subtask_id'] as String).toSet();
    final newIds = task.subtasks.map((s) => s.id).toSet();

    // Delete removed
    for (final oldId in existingIds.difference(newIds)) {
      await _subtaskDao.deleteSubtask(oldId);
    }

    // Insert or update existing
    for (var i = 0; i < task.subtasks.length; i++) {
      final s = task.subtasks[i];
      await _subtaskDao.insertSubtask({
        'subtask_id': s.id.isEmpty ? _uuid.v4() : s.id,
        'task_id': task.id,
        'title': s.title,
        'is_completed': s.isCompleted ? 1 : 0,
        'order_index': i,
      });
    }

    // 3. Synchronise tags
    final tagIds = <String>[];
    for (final tag in task.tags) {
      await _tagDao.insertTag({
        'tag_id': tag.id,
        'user_id': userId,
        'name': tag.name,
        'color_hex': tag.colorHex,
      });
      tagIds.add(tag.id);
    }
    await _tagDao.setTagsForTask(task.id, tagIds);

    // 4. Update reminder
    await _reminderDao.deleteForTask(task.id);
    if (task.reminderInterval != null && task.dueDate != null) {
      final remindAt = _calculateReminderTime(task.dueDate!, task.reminderInterval!);
      if (remindAt != null) {
        await _reminderDao.insertReminder({
          'reminder_id': _uuid.v4(),
          'task_id': task.id,
          'remind_at': remindAt.toIso8601String(),
          'type': task.reminderInterval!,
          'is_triggered': 0,
        });
      }
    }

    _notifySubscribers(userId);
  }

  @override
  Future<void> deleteTask(
    String taskId, {
    String userId = 'u1',
    bool recordPending = true,
  }) async {
    await _taskDao.deleteTask(taskId, userId: recordPending ? userId : null);
    _notifySubscribers(userId);
  }

  @override
  Future<void> markTasksSynced(List<String> taskIds, {String userId = 'u1'}) async {
    for (final id in taskIds) {
      await _taskDao.updateSyncStatus(id, 'synced');
    }
    _notifySubscribers(userId);
  }

  @override
  Future<void> clearUserData(String userId) async {
    await _taskDao.deleteAllTasksForUser(userId);
    _notifySubscribers(userId);
  }

  @override
  Future<void> migrateUserData({
    required String fromUserId,
    required String toUserId,
  }) async {
    if (fromUserId == toUserId) return;
    await _ensureUser(toUserId);
    await _projectDao.reassignProjectsUser(fromUserId: fromUserId, toUserId: toUserId);
    await _tagDao.reassignTagsUser(fromUserId: fromUserId, toUserId: toUserId);
    await _taskDao.reassignTasksUser(fromUserId: fromUserId, toUserId: toUserId);
    _projectCache.clear();
    _notifySubscribers(toUserId);
  }

  // ─── Hydration & Helpers ──────────────────────────────────────────────────

  Future<List<TaskModel>> _hydrateAll(List<Map<String, dynamic>> rows) {
    return Future.wait(rows.map((row) => _hydrateTask(row)));
  }

  Future<TaskModel> _hydrateTask(Map<String, dynamic> row) async {
    final taskId = row['task_id'] as String;

    // Subtasks
    final subRows = await _subtaskDao.getSubtasksForTask(taskId);
    final subtasks = subRows.map((s) {
      return SubtaskModel(
        id: s['subtask_id'] as String,
        taskId: taskId,
        title: s['title'] as String,
        isCompleted: (s['is_completed'] as int? ?? 0) == 1,
        orderIndex: s['order_index'] as int? ?? 0,
      );
    }).toList();

    // Tags
    final tagRows = await _tagDao.getTagsForTask(taskId);
    final tags = tagRows.map((t) {
      return TagModel(
        id: t['tag_id'] as String,
        name: t['name'] as String,
        colorHex: t['color_hex'] as String? ?? '#64748B',
      );
    }).toList();

    // Project (with in-memory cache)
    String? projectName;
    String? projectColor;
    final projectId = row['project_id'] as String?;
    if (projectId != null) {
      if (_projectCache.containsKey(projectId)) {
        final cached = _projectCache[projectId]!;
        projectName = cached['name'];
        projectColor = cached['color'];
      } else {
        final proj = await _projectDao.getProjectById(projectId);
        if (proj != null) {
          projectName = proj['name'] as String?;
          projectColor = proj['color_hex'] as String?;
          _projectCache[projectId] = {
            'name': projectName,
            'color': projectColor,
          };
        }
      }
    }

    // Reminders
    final activeReminders = await _reminderDao.getActiveRemindersForTask(taskId);
    final reminderInterval = activeReminders.isNotEmpty
        ? activeReminders.first['type'] as String?
        : null;

    final isPinnedVal = row['is_pinned'];
    final isPinned = isPinnedVal == 1 || isPinnedVal == true;

    return TaskModel(
      id: taskId,
      title: row['title'] as String,
      description: row['description'] as String?,
      priority: row['priority'] as String? ?? 'medium',
      status: row['status'] as String? ?? 'todo',
      dueDate: _parseDate(row['due_date']),
      completedAt: _parseDate(row['completed_at']),
      isPinned: isPinned,
      projectId: projectId,
      projectName: projectName,
      projectColorHex: projectColor,
      tags: tags,
      subtasks: subtasks,
      reminderInterval: reminderInterval,
      syncStatus: row['sync_status'] as String? ?? 'synced',
      createdAt: _parseDate(row['created_at']) ?? DateTime.now(),
      updatedAt: _parseDate(row['updated_at']) ?? DateTime.now(),
    );
  }

  DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value.toLocal();
    if (value is String && value.isNotEmpty) {
      return DateTime.tryParse(value)?.toLocal();
    }
    return null;
  }

  DateTime? _calculateReminderTime(DateTime due, String interval) {
    switch (interval) {
      case '15_min_before':
        return due.subtract(const Duration(minutes: 15));
      case '1_hour_before':
        return due.subtract(const Duration(hours: 1));
      case '24_hours_before':
        return due.subtract(const Duration(days: 1));
      default:
        return due;
    }
  }

  Future<void> _ensureUser(String userId) async {
    if (_ensuredUsers.contains(userId)) return;
    await _userDao.ensureUserExists(
      userId: userId,
      email: '$userId@todo.app',
      fullName: 'Користувач',
    );
    _ensuredUsers.add(userId);
  }

  Future<bool> _isUserSeeded(String userId) async {
    try {
      final db = await LocalDatabase.instance.database;
      final rows = await db.query(
        'app_metadata',
        where: 'key = ?',
        whereArgs: ['seeded_$userId'],
        limit: 1,
      );
      return rows.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<void> _markUserSeeded(String userId) async {
    try {
      final db = await LocalDatabase.instance.database;
      await db.insert(
        'app_metadata',
        {'key': 'seeded_$userId', 'value': 'true'},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (_) {}
  }

  Future<void> _ensureSeeded(String userId) async {
    await _ensureUser(userId);
    if (await _isUserSeeded(userId)) {
      return;
    }

    final existing = await _taskDao.getActiveTasks(userId);
    if (existing.isNotEmpty) {
      await _markUserSeeded(userId);
      return;
    }

    // Seed default projects once
    for (final p in MockData.initialProjects) {
      _projectCache[p.id] = {
        'name': p.name,
        'color': p.colorHex,
      };
      await _projectDao.insertProject({
        'project_id': p.id,
        'user_id': userId,
        'name': p.name,
        'color_hex': p.colorHex,
        'icon_name': p.iconName,
        'is_default': p.isDefault ? 1 : 0,
      });
    }

    // Seed initial tasks once
    final initialTasks = MockData.getInitialTasks();
    for (final t in initialTasks) {
      await saveTask(t, userId: userId, notify: false);
    }

    await _markUserSeeded(userId);
  }

  void _notifySubscribers(String userId) {
    _refreshTasks(userId);
    _refreshPinnedTasks(userId);
  }

  Future<void> _refreshTasks(String userId) async {
    if (_tasksStreamController.isClosed) return;
    try {
      await _ensureSeeded(userId);
      final rows = await _taskDao.getActiveTasks(userId);
      final tasks = await _hydrateAll(rows);
      if (!_tasksStreamController.isClosed) {
        _tasksStreamController.add(tasks);
      }
    } catch (e) {
      if (!_tasksStreamController.isClosed) {
        _tasksStreamController.addError(e);
      }
    }
  }

  Future<void> _refreshPinnedTasks(String userId) async {
    if (_pinnedStreamController.isClosed) return;
    try {
      await _ensureSeeded(userId);
      final rows = await _taskDao.getPinnedTasks(userId);
      final tasks = await _hydrateAll(rows);
      if (!_pinnedStreamController.isClosed) {
        _pinnedStreamController.add(tasks);
      }
    } catch (e) {
      if (!_pinnedStreamController.isClosed) {
        _pinnedStreamController.addError(e);
      }
    }
  }

  void dispose() {
    _tasksStreamController.close();
    _pinnedStreamController.close();
  }
}
