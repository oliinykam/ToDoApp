import 'package:flutter_test/flutter_test.dart';
import 'package:prof_prac_todo/domain/models/task_model.dart';
import 'package:prof_prac_todo/domain/observers/task_observer.dart';
import 'package:prof_prac_todo/domain/repositories/i_sync_notification.dart';
import 'package:prof_prac_todo/domain/repositories/i_task_repository.dart';
import 'package:prof_prac_todo/domain/usecases/task_usecases.dart';

class MockNotificationService implements INotificationService {
  final List<String> canceledTasks = [];
  final List<String> scheduledTasks = [];

  @override
  Future<bool> initialise() async => true;

  @override
  Future<void> cancelRemindersForTask(String taskId) async {
    canceledTasks.add(taskId);
  }

  @override
  Future<void> cancelReminder(String reminderId) async {}

  @override
  Future<void> scheduleReminder({
    required String reminderId,
    required String taskId,
    required String taskTitle,
    required DateTime scheduledAt,
  }) async {
    scheduledTasks.add(taskId);
  }
}

class MockTaskRepositorySimple implements ITaskRepository {
  TaskModel? lastSaved;
  TaskModel? lastUpdated;

  @override
  Future<void> saveTask(TaskModel task, {String userId = 'u1', bool notify = true}) async {
    lastSaved = task;
  }

  @override
  Future<void> updateTask(TaskModel task, {String userId = 'u1'}) async {
    lastUpdated = task;
  }

  @override
  Future<void> deleteTask(String taskId, {String userId = 'u1', bool recordPending = true}) async {}

  @override
  Future<TaskModel?> getTaskById(String taskId) async => null;

  @override
  Future<List<TaskModel>> getPendingMutations(String userId) async => [];

  @override
  Future<void> markTasksSynced(List<String> taskIds, {String userId = 'u1'}) async {}

  @override
  Future<List<TaskModel>> searchTasks(String userId, String query) async => [];

  @override
  Stream<List<TaskModel>> watchTasks(String userId) => Stream.value([]);

  @override
  Stream<List<TaskModel>> watchPinnedTasks(String userId) => Stream.value([]);

  @override
  Future<void> clearUserData(String userId) async {}

  @override
  Future<void> migrateUserData({required String fromUserId, required String toUserId}) async {}
}

void main() {
  group('GoF Observer Pattern Tests (TaskObserver & TaskEventPublisher)', () {
    late TaskEventPublisher publisher;
    late TaskModel sampleTask;

    setUp(() {
      publisher = TaskEventPublisher.instance;
      publisher.resetForTesting();

      sampleTask = TaskModel(
        id: 'task-obs-1',
        title: 'Тестове завдання для спостерігача',
        priority: 'high',
        status: 'todo',
        createdAt: DateTime.now().toUtc(),
        updatedAt: DateTime.now().toUtc(),
      );
    });

    test('Subscribe and notify dispatches events to registered observers', () {
      final audit = AuditLogObserver();
      publisher.subscribe(audit);

      final event = TaskEvent(type: TaskLifecycleEvent.created, task: sampleTask);
      publisher.notify(event);

      expect(audit.history.length, 1);
      expect(audit.history.first.taskId, 'task-obs-1');
      expect(audit.history.first.event, TaskLifecycleEvent.created);
    });

    test('Unsubscribe stops delivering events to detached observer', () {
      final audit = AuditLogObserver();
      publisher.subscribe(audit);
      publisher.unsubscribe(audit);

      publisher.notify(TaskEvent(type: TaskLifecycleEvent.created, task: sampleTask));
      expect(audit.history.isEmpty, true);
    });

    test('StreakGamificationObserver updates counts on completed and restored events', () {
      final streakObserver = StreakGamificationObserver();
      publisher.subscribe(streakObserver);

      // Task completed
      publisher.notify(TaskEvent(type: TaskLifecycleEvent.completed, task: sampleTask));
      expect(streakObserver.completedCount, 1);
      expect(streakObserver.activeStreak, 1);

      // Task restored (undo completion)
      publisher.notify(TaskEvent(type: TaskLifecycleEvent.restored, task: sampleTask));
      expect(streakObserver.completedCount, 0);
      expect(streakObserver.activeStreak, 0);
    });

    test('ReminderTaskObserver cancels notifications on task deletion or completion', () {
      final mockNotif = MockNotificationService();
      final reminderObserver = ReminderTaskObserver(mockNotif);
      publisher.subscribe(reminderObserver);

      publisher.notify(TaskEvent(type: TaskLifecycleEvent.completed, task: sampleTask));
      publisher.notify(TaskEvent(type: TaskLifecycleEvent.deleted, task: sampleTask));

      expect(mockNotif.canceledTasks.length, 2);
      expect(mockNotif.canceledTasks, ['task-obs-1', 'task-obs-1']);
    });

    test('CompleteTaskUseCase notifies observers upon completion without direct coupling', () async {
      final repo = MockTaskRepositorySimple();
      final notif = MockNotificationService();
      final audit = AuditLogObserver();
      final streak = StreakGamificationObserver();

      publisher.subscribe(audit);
      publisher.subscribe(streak);

      final useCase = CompleteTaskUseCase(repo: repo, notifications: notif);
      await useCase.execute(sampleTask);

      expect(streak.completedCount, 1);
      expect(audit.history.length, 1);
      expect(audit.history.first.event, TaskLifecycleEvent.completed);
    });
  });
}
