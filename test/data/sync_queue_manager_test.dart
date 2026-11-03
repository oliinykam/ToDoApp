import 'package:flutter_test/flutter_test.dart';
import 'package:prof_prac_todo/data/sync/sync_queue_manager.dart';
import 'package:prof_prac_todo/domain/models/task_model.dart';
import 'package:prof_prac_todo/domain/repositories/i_task_repository.dart';

class MockTaskRepository implements ITaskRepository {
  List<TaskModel> pendingTasks = [];

  @override
  Future<List<TaskModel>> getPendingMutations(String userId) async {
    return pendingTasks;
  }

  @override
  Future<void> saveTask(TaskModel task, {String userId = 'u1', bool notify = true}) async {}

  @override
  Future<void> updateTask(TaskModel task, {String userId = 'u1'}) async {}

  @override
  Future<void> deleteTask(String taskId, {String userId = 'u1', bool recordPending = true}) async {}

  @override
  Future<TaskModel?> getTaskById(String taskId) async => null;

  @override
  Future<List<TaskModel>> searchTasks(String userId, String query) async => [];

  @override
  Stream<List<TaskModel>> watchTasks(String userId) => Stream.value([]);

  @override
  Stream<List<TaskModel>> watchPinnedTasks(String userId) => Stream.value([]);

  @override
  Future<void> clearUserData(String userId) async {
    pendingTasks.clear();
  }

  @override
  Future<void> migrateUserData({
    required String fromUserId,
    required String toUserId,
  }) async {}
}

void main() {
  group('SyncQueueManager Tests', () {
    test('Initial sync state is idle with 0 pending', () {
      final repo = MockTaskRepository();
      final manager = SyncQueueManager(taskRepository: repo);

      expect(manager.currentState.status, SyncStatus.idle);
      expect(manager.currentState.pendingCount, 0);
    });

    test('syncPendingQueue with no pending tasks transitions to success', () async {
      final repo = MockTaskRepository();
      final manager = SyncQueueManager(taskRepository: repo);

      await manager.syncPendingQueue('u1');

      expect(manager.currentState.status, SyncStatus.success);
      expect(manager.currentState.pendingCount, 0);
      expect(manager.currentState.lastSyncTime, isNotNull);
    });

    test('handleNetworkChange triggers sync when online', () async {
      final repo = MockTaskRepository();
      final manager = SyncQueueManager(taskRepository: repo);

      manager.handleNetworkChange(isOnline: true, userId: 'u1');
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(manager.currentState.status, SyncStatus.success);
    });
  });
}
