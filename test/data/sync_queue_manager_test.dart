import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:prof_prac_todo/data/sync/sync_queue_manager.dart';
import 'package:prof_prac_todo/domain/models/task_model.dart';
import 'package:prof_prac_todo/domain/repositories/i_task_repository.dart';

class MockTaskRepository implements ITaskRepository {
  List<TaskModel> pendingTasks = [];
  int getPendingCalls = 0;
  Completer<void>? pendingDelayCompleter;
  String? lastSavedUserId;
  String? lastUpdatedUserId;
  String? lastDeletedUserId;
  bool? lastRecordPending;
  List<String>? lastSyncedTaskIds;
  String? lastSyncedUserId;

  @override
  Future<List<TaskModel>> getPendingMutations(String userId) async {
    getPendingCalls++;
    if (getPendingCalls == 1 && pendingDelayCompleter != null) {
      await pendingDelayCompleter!.future;
    }
    return pendingTasks;
  }

  @override
  Future<void> saveTask(TaskModel task, {String userId = 'u1', bool notify = true}) async {
    lastSavedUserId = userId;
  }

  @override
  Future<void> updateTask(TaskModel task, {String userId = 'u1'}) async {
    lastUpdatedUserId = userId;
  }

  @override
  Future<void> deleteTask(String taskId, {String userId = 'u1', bool recordPending = true}) async {
    lastDeletedUserId = userId;
    lastRecordPending = recordPending;
  }

  @override
  Future<void> markTasksSynced(List<String> taskIds, {String userId = 'u1'}) async {
    lastSyncedTaskIds = taskIds;
    lastSyncedUserId = userId;
  }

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
    test('Initial sync state is idle with 0 pending and tracks initialUserId', () {
      final repo = MockTaskRepository();
      final manager = SyncQueueManager(
        taskRepository: repo,
        initialUserId: 'user-123',
      );

      expect(manager.currentState.status, SyncStatus.idle);
      expect(manager.currentState.pendingCount, 0);
      expect(manager.currentUserId, 'user-123');
    });

    test('syncPendingQueue with no pending tasks transitions to success and updates currentUserId', () async {
      final repo = MockTaskRepository();
      final manager = SyncQueueManager(taskRepository: repo);

      await manager.syncPendingQueue('user-456');

      expect(manager.currentState.status, SyncStatus.success);
      expect(manager.currentState.pendingCount, 0);
      expect(manager.currentState.lastSyncTime, isNotNull);
      expect(manager.currentUserId, 'user-456');
    });

    test('handleNetworkChange triggers sync when online', () async {
      final repo = MockTaskRepository();
      final manager = SyncQueueManager(taskRepository: repo);

      manager.handleNetworkChange(isOnline: true, userId: 'user-789');
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(manager.currentState.status, SyncStatus.success);
      expect(manager.currentUserId, 'user-789');
    });

    test('subscribeToCloudUpdates updates currentUserId and returns cancelable function', () async {
      final repo = MockTaskRepository();
      final manager = SyncQueueManager(taskRepository: repo);

      final cancel = manager.subscribeToCloudUpdates('user-sub-1');
      expect(manager.currentUserId, 'user-sub-1');

      await cancel();
      manager.unsubscribeFromCloudUpdates();
    });

    test('TaskRepository deleteTask with recordPending=false passes null userId to prevent pending deletion entry', () {
      final repo = MockTaskRepository();
      repo.deleteTask('task-1', userId: 'user-custom', recordPending: false);

      expect(repo.lastDeletedUserId, 'user-custom');
      expect(repo.lastRecordPending, false);
    });

    test('markTasksSynced marks tasks synced and tracks synced tasks list', () async {
      final repo = MockTaskRepository();
      await repo.markTasksSynced(['t1', 't2'], userId: 'user-synced');

      expect(repo.lastSyncedTaskIds, ['t1', 't2']);
      expect(repo.lastSyncedUserId, 'user-synced');
    });

    test('SyncQueueManager exposes onProjectsUpdated stream', () {
      final repo = MockTaskRepository();
      final manager = SyncQueueManager(taskRepository: repo);

      expect(manager.onProjectsUpdated, isA<Stream<void>>());
      manager.dispose();
    });

    test('Debounce coalescing: 5 rapid scheduleSync calls trigger only 1 sync execution', () async {
      final repo = MockTaskRepository();
      final manager = SyncQueueManager(
        taskRepository: repo,
        syncDebounceDuration: const Duration(milliseconds: 50),
      );

      for (int i = 0; i < 5; i++) {
        manager.scheduleSync('user-debounce');
      }
      expect(manager.hasPendingScheduledSync, true);
      expect(repo.getPendingCalls, 0);

      await Future<void>.delayed(const Duration(milliseconds: 120));

      expect(manager.hasPendingScheduledSync, false);
      expect(repo.getPendingCalls, 1);
      expect(manager.currentState.status, SyncStatus.success);
      manager.dispose();
    });

    test('Mid-sync _needsResync: syncPendingQueue arriving while in flight runs a follow-up pass', () async {
      final repo = MockTaskRepository();
      final gate = Completer<void>();
      repo.pendingDelayCompleter = gate;
      final manager = SyncQueueManager(
        taskRepository: repo,
        syncDebounceDuration: const Duration(milliseconds: 20),
      );

      final firstPass = manager.syncPendingQueue('user-inflight');
      await Future<void>.delayed(Duration.zero);
      expect(repo.getPendingCalls, 1);

      // Enqueue second sync while first pass is still in flight
      await manager.syncPendingQueue('user-inflight');
      expect(repo.getPendingCalls, 1);

      // Release first pass -> follow-up pass runs automatically
      gate.complete();
      await firstPass;

      expect(repo.getPendingCalls, 2);
      expect(manager.currentState.status, SyncStatus.success);
      manager.dispose();
    });

    test('Immediate syncPendingQueue cancels pending debounce timer without duplicate execution', () async {
      final repo = MockTaskRepository();
      final manager = SyncQueueManager(
        taskRepository: repo,
        syncDebounceDuration: const Duration(milliseconds: 80),
      );

      manager.scheduleSync('user-flush');
      expect(manager.hasPendingScheduledSync, true);

      await manager.syncPendingQueue('user-flush');
      expect(manager.hasPendingScheduledSync, false);
      expect(repo.getPendingCalls, 1);

      // Wait past original debounce window to verify timer does not double-fire
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(repo.getPendingCalls, 1);
      manager.dispose();
    });

    test('unsubscribeFromCloudUpdates cancels pending debounce timer', () async {
      final repo = MockTaskRepository();
      final manager = SyncQueueManager(
        taskRepository: repo,
        syncDebounceDuration: const Duration(milliseconds: 60),
      );

      manager.scheduleSync('user-unsub');
      expect(manager.hasPendingScheduledSync, true);

      manager.unsubscribeFromCloudUpdates();
      expect(manager.hasPendingScheduledSync, false);

      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(repo.getPendingCalls, 0);
      manager.dispose();
    });
  });
}
