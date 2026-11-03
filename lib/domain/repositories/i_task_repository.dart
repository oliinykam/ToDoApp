import '../../domain/models/task_model.dart';

/// Abstract contract for the task data layer.
///
/// UI and UseCases depend only on this interface (Dependency Inversion).
/// Concrete implementations can swap SQLite ↔ Firestore without touching domain logic.
abstract class ITaskRepository {
  /// Returns a reactive stream of all non-archived tasks for [userId].
  Stream<List<TaskModel>> watchTasks(String userId);

  /// Returns a reactive stream of pinned tasks for [userId].
  Stream<List<TaskModel>> watchPinnedTasks(String userId);

  /// One-shot read: returns a single task, or null.
  Future<TaskModel?> getTaskById(String taskId);

  /// Full-text search across title and description.
  Future<List<TaskModel>> searchTasks(String userId, String query);

  /// Persist a new task locally (sync_status = 'pending').
  Future<void> saveTask(TaskModel task, {String userId = 'u1', bool notify = true});

  /// Update an existing task locally (sync_status = 'pending').
  Future<void> updateTask(TaskModel task, {String userId = 'u1'});

  /// Delete a task locally (cascade subtasks + reminders).
  Future<void> deleteTask(String taskId, {String userId = 'u1', bool recordPending = true});

  /// Marks specified tasks as synced in the local cache and notifies subscribers.
  Future<void> markTasksSynced(List<String> taskIds, {String userId = 'u1'});

  /// Returns all tasks that need to be replicated to Firestore.
  Future<List<TaskModel>> getPendingMutations(String userId);

  /// Purges all local tasks for [userId] (used upon logout or account deletion).
  Future<void> clearUserData(String userId);

  /// Migrates all tasks, projects, and tags from [fromUserId] to [toUserId].
  Future<void> migrateUserData({
    required String fromUserId,
    required String toUserId,
  });
}
