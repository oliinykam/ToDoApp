import 'package:flutter_test/flutter_test.dart';
import 'package:prof_prac_todo/domain/models/subtask_model.dart';
import 'package:prof_prac_todo/domain/models/task_model.dart';
import 'package:prof_prac_todo/domain/observers/task_observer.dart';
import 'package:prof_prac_todo/domain/repositories/i_sync_notification.dart';
import 'package:prof_prac_todo/domain/repositories/i_task_repository.dart';
import 'package:prof_prac_todo/domain/usecases/task_usecases.dart';
import 'package:prof_prac_todo/presentation/blocs/task/task_cubit.dart';

class MockNotificationService implements INotificationService {
  final List<String> canceledTasks = [];
  final List<String> scheduledTasks = [];
  final List<String> operations = [];

  @override
  Future<bool> initialise() async => true;

  @override
  Future<void> cancelRemindersForTask(String taskId) async {
    canceledTasks.add(taskId);
    operations.add('cancel:$taskId');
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
    operations.add('schedule:$taskId');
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

    test('ReminderTaskObserver cancels old reminders before scheduling on updated and skips past reminders', () {
      final mockNotif = MockNotificationService();
      final reminderObserver = ReminderTaskObserver(mockNotif);
      publisher.subscribe(reminderObserver);

      final futureDue = DateTime.now().add(const Duration(hours: 4));
      final updatedFutureTask = sampleTask.copyWith(
        dueDate: futureDue,
        reminderInterval: '1_hour_before',
      );

      publisher.notify(TaskEvent(type: TaskLifecycleEvent.updated, task: updatedFutureTask));
      expect(mockNotif.operations, ['cancel:task-obs-1', 'schedule:task-obs-1']);

      // Past reminder should cancel existing reminders and NOT schedule a past notification
      mockNotif.operations.clear();
      final pastDue = DateTime.now().subtract(const Duration(hours: 2));
      final updatedPastTask = sampleTask.copyWith(
        dueDate: pastDue,
        reminderInterval: '15_min_before',
      );
      publisher.notify(TaskEvent(type: TaskLifecycleEvent.updated, task: updatedPastTask));
      expect(mockNotif.operations, ['cancel:task-obs-1']);
    });

    test('UpdateTaskUseCase, DeleteTaskUseCase, and RestoreTaskUseCase notify observers', () async {
      final repo = MockTaskRepositorySimple();
      final notif = MockNotificationService();
      final audit = AuditLogObserver();
      final streak = StreakGamificationObserver();
      publisher.subscribe(audit);
      publisher.subscribe(streak);

      final updateUseCase = UpdateTaskUseCase(repo: repo, notifications: notif);
      final deleteUseCase = DeleteTaskUseCase(repo: repo, notifications: notif);
      final restoreUseCase = RestoreTaskUseCase(repo: repo);

      final updated = await updateUseCase.execute(sampleTask);
      await restoreUseCase.execute(updated);
      await deleteUseCase.execute(updated.id);

      expect(
        audit.history.map((r) => r.event).toList(),
        [
          TaskLifecycleEvent.updated,
          TaskLifecycleEvent.restored,
          TaskLifecycleEvent.deleted,
        ],
      );
    });
  });

  group('TaskCubit -> TaskEventPublisher End-to-End Integration', () {
    late TaskEventPublisher publisher;
    late MockNotificationService mockNotif;
    late ReminderTaskObserver reminderObserver;
    late StreakGamificationObserver streakObserver;
    late AuditLogObserver auditObserver;
    late TaskCubit cubit;

    setUp(() {
      publisher = TaskEventPublisher.instance;
      publisher.resetForTesting();

      mockNotif = MockNotificationService();
      reminderObserver = ReminderTaskObserver(mockNotif);
      streakObserver = StreakGamificationObserver();
      auditObserver = AuditLogObserver();

      publisher
        ..subscribe(reminderObserver)
        ..subscribe(streakObserver)
        ..subscribe(auditObserver);

      cubit = TaskCubit();
    });

    tearDown(() async {
      await cubit.close();
      publisher.resetForTesting();
    });

    test('saveTask publishes created for new task and updated for existing task', () {
      final futureDue = DateTime.now().add(const Duration(hours: 5));
      final newTask = TaskModel(
        id: 'cubit-obs-1',
        title: 'Завдання з нагадуванням',
        dueDate: futureDue,
        reminderInterval: '15_min_before',
      );

      cubit.saveTask(newTask);
      expect(auditObserver.history.last.event, TaskLifecycleEvent.created);
      expect(auditObserver.history.last.taskId, 'cubit-obs-1');
      expect(mockNotif.operations, ['schedule:cubit-obs-1']);

      mockNotif.operations.clear();
      final edited = cubit.state.tasks.firstWhere((t) => t.id == 'cubit-obs-1').copyWith(
            title: 'Оновлене завдання',
            dueDate: DateTime.now().add(const Duration(hours: 8)),
          );
      cubit.saveTask(edited);

      expect(auditObserver.history.last.event, TaskLifecycleEvent.updated);
      expect(auditObserver.history.last.taskTitle, 'Оновлене завдання');
      expect(mockNotif.operations, ['cancel:cubit-obs-1', 'schedule:cubit-obs-1']);
    });

    test('toggleTaskCompletion publishes completed and restored across all observers', () {
      final task = TaskModel(
        id: 'cubit-obs-2',
        title: 'Стрік завдання',
        dueDate: DateTime.now().add(const Duration(hours: 6)),
        reminderInterval: '1_hour_before',
      );
      cubit.saveTask(task);
      mockNotif.operations.clear();

      // Complete
      cubit.toggleTaskCompletion('cubit-obs-2');
      expect(streakObserver.completedCount, 1);
      expect(streakObserver.activeStreak, 1);
      expect(auditObserver.history.last.event, TaskLifecycleEvent.completed);
      expect(mockNotif.operations, ['cancel:cubit-obs-2']);

      // Restore back to todo
      mockNotif.operations.clear();
      cubit.toggleTaskCompletion('cubit-obs-2');
      expect(streakObserver.completedCount, 0);
      expect(streakObserver.activeStreak, 0);
      expect(auditObserver.history.last.event, TaskLifecycleEvent.restored);
      expect(mockNotif.operations, ['schedule:cubit-obs-2']);
    });

    test('toggleSubtaskCompletion publishes completed when all subtasks finish and restored when uncompleted', () {
      final task = TaskModel(
        id: 'cubit-obs-3',
        title: 'Завдання з підзавданнями',
        subtasks: const [
          SubtaskModel(id: 'sub-1', taskId: 'cubit-obs-3', title: 'Підзавдання 1', isCompleted: true),
          SubtaskModel(id: 'sub-2', taskId: 'cubit-obs-3', title: 'Підзавдання 2', isCompleted: false),
        ],
      );
      cubit.saveTask(task);
      final eventsBefore = auditObserver.history.length;

      // Completing last subtask completes parent task
      cubit.toggleSubtaskCompletion('cubit-obs-3', 'sub-2');
      expect(auditObserver.history.length, eventsBefore + 1);
      expect(auditObserver.history.last.event, TaskLifecycleEvent.completed);
      expect(streakObserver.completedCount, 1);
      expect(mockNotif.canceledTasks, contains('cubit-obs-3'));

      // Unchecking a subtask restores parent from completed to active
      cubit.toggleSubtaskCompletion('cubit-obs-3', 'sub-1');
      expect(auditObserver.history.length, eventsBefore + 2);
      expect(auditObserver.history.last.event, TaskLifecycleEvent.restored);
      expect(streakObserver.completedCount, 0);
    });

    test('rescheduleTask, deleteTask, and undoDelete notify observers end-to-end', () {
      final task = TaskModel(
        id: 'cubit-obs-4',
        title: 'Перенесене завдання',
        dueDate: DateTime.now().add(const Duration(hours: 3)),
        reminderInterval: '15_min_before',
      );
      cubit.saveTask(task);
      mockNotif.operations.clear();

      // Reschedule
      cubit.rescheduleTask('cubit-obs-4', DateTime.now().add(const Duration(days: 1)));
      expect(auditObserver.history.last.event, TaskLifecycleEvent.updated);
      expect(mockNotif.operations, ['cancel:cubit-obs-4', 'schedule:cubit-obs-4']);

      // Delete existing task
      mockNotif.operations.clear();
      cubit.deleteTask('cubit-obs-4');
      expect(auditObserver.history.last.event, TaskLifecycleEvent.deleted);
      expect(mockNotif.operations, ['cancel:cubit-obs-4']);

      // Delete missing task does not emit deleted
      final countAfterDelete = auditObserver.history.length;
      cubit.deleteTask('non-existent-id');
      expect(auditObserver.history.length, countAfterDelete);

      // Undo delete restores task and reschedules reminder
      mockNotif.operations.clear();
      cubit.undoDelete();
      expect(auditObserver.history.last.event, TaskLifecycleEvent.restored);
      expect(mockNotif.operations, ['schedule:cubit-obs-4']);
    });
  });
}
