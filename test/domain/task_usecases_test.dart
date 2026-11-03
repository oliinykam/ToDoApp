import 'package:flutter_test/flutter_test.dart';
import 'package:prof_prac_todo/domain/models/task_model.dart';
import 'package:prof_prac_todo/domain/repositories/i_sync_notification.dart';
import 'package:prof_prac_todo/domain/repositories/i_task_repository.dart';
import 'package:prof_prac_todo/domain/usecases/task_usecases.dart';

class FakeTaskRepository implements ITaskRepository {
  final Map<String, TaskModel> storage = {};

  @override
  Future<void> saveTask(TaskModel task, {String userId = 'u1', bool notify = true}) async {
    storage[task.id] = task;
  }

  @override
  Future<void> updateTask(TaskModel task, {String userId = 'u1'}) async {
    storage[task.id] = task;
  }

  @override
  Future<void> deleteTask(String taskId, {String userId = 'u1', bool recordPending = true}) async {
    storage.remove(taskId);
  }

  @override
  Future<void> markTasksSynced(List<String> taskIds, {String userId = 'u1'}) async {
    for (final id in taskIds) {
      if (storage.containsKey(id)) {
        storage[id] = storage[id]!.copyWith(syncStatus: 'synced');
      }
    }
  }

  @override
  Future<TaskModel?> getTaskById(String taskId) async {
    return storage[taskId];
  }

  @override
  Future<List<TaskModel>> getPendingMutations(String userId) async {
    return storage.values.where((t) => t.syncStatus == 'pending').toList();
  }

  @override
  Future<List<TaskModel>> searchTasks(String userId, String query) async {
    return storage.values
        .where((t) => t.title.toLowerCase().contains(query.toLowerCase()))
        .toList();
  }

  @override
  Stream<List<TaskModel>> watchTasks(String userId) {
    return Stream.value(storage.values.toList());
  }

  @override
  Stream<List<TaskModel>> watchPinnedTasks(String userId) {
    return Stream.value(storage.values.where((t) => t.isPinned).toList());
  }

  @override
  Future<void> clearUserData(String userId) async {
    storage.clear();
  }

  @override
  Future<void> migrateUserData({
    required String fromUserId,
    required String toUserId,
  }) async {}
}

class FakeNotificationService implements INotificationService {
  final List<String> scheduledReminders = [];
  final List<String> cancelledReminders = [];
  final List<String> cancelledTasks = [];

  @override
  Future<bool> initialise() async => true;

  @override
  Future<void> scheduleReminder({
    required String reminderId,
    required String taskId,
    required String taskTitle,
    required DateTime scheduledAt,
  }) async {
    scheduledReminders.add(reminderId);
  }

  @override
  Future<void> cancelReminder(String reminderId) async {
    cancelledReminders.add(reminderId);
  }

  @override
  Future<void> cancelRemindersForTask(String taskId) async {
    cancelledTasks.add(taskId);
  }
}

void main() {
  group('TaskUseCases Tests', () {
    late FakeTaskRepository repo;
    late FakeNotificationService notifications;

    setUp(() {
      repo = FakeTaskRepository();
      notifications = FakeNotificationService();
    });

    test('CreateTaskUseCase validates and saves task with sync_status=pending', () async {
      final useCase = CreateTaskUseCase(repo: repo, notifications: notifications);

      final task = await useCase.execute(
        userId: 'u1',
        title: 'Підготувати звіт до лабораторної',
        priority: 'high',
        dueDate: DateTime.now().add(const Duration(days: 2)),
        reminderInterval: '1_hour_before',
      );

      expect(task.title, 'Підготувати звіт до лабораторної');
      expect(task.syncStatus, 'pending');
      expect(repo.storage.containsKey(task.id), true);
      expect(notifications.scheduledReminders.isNotEmpty, true);
    });

    test('CreateTaskUseCase throws on invalid title', () async {
      final useCase = CreateTaskUseCase(repo: repo, notifications: notifications);

      expect(
        () => useCase.execute(userId: 'u1', title: ''),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('CompleteTaskUseCase sets completed status and cancels reminders', () async {
      final createUseCase = CreateTaskUseCase(repo: repo, notifications: notifications);
      final completeUseCase = CompleteTaskUseCase(repo: repo, notifications: notifications);

      final task = await createUseCase.execute(
        userId: 'u1',
        title: 'Завдання для виконання',
      );

      final completed = await completeUseCase.execute(task);
      expect(completed.isCompleted, true);
      expect(completed.completedAt, isNotNull);
      expect(completed.syncStatus, 'pending');
      expect(notifications.cancelledTasks.contains(task.id), true);
    });

    test('ArchiveTaskUseCase archives task and cancels reminders', () async {
      final createUseCase = CreateTaskUseCase(repo: repo, notifications: notifications);
      final archiveUseCase = ArchiveTaskUseCase(repo: repo, notifications: notifications);

      final task = await createUseCase.execute(
        userId: 'u1',
        title: 'Завдання в архів',
      );

      final archived = await archiveUseCase.execute(task);
      expect(archived.status, 'archived');
      expect(archived.syncStatus, 'pending');
      expect(notifications.cancelledTasks.contains(task.id), true);
    });

    test('TogglePinUseCase flips isPinned flag and marks pending', () async {
      final createUseCase = CreateTaskUseCase(repo: repo, notifications: notifications);
      final pinUseCase = TogglePinUseCase(repo: repo);

      final task = await createUseCase.execute(
        userId: 'u1',
        title: 'Закріпити завдання',
        isPinned: false,
      );

      final pinned = await pinUseCase.execute(task);
      expect(pinned.isPinned, true);
      expect(pinned.syncStatus, 'pending');

      final unpinned = await pinUseCase.execute(pinned);
      expect(unpinned.isPinned, false);
    });

    test('DeleteTaskUseCase cancels notifications and removes from repo', () async {
      final createUseCase = CreateTaskUseCase(repo: repo, notifications: notifications);
      final deleteUseCase = DeleteTaskUseCase(repo: repo, notifications: notifications);

      final task = await createUseCase.execute(
        userId: 'u1',
        title: 'Завдання на видалення',
      );

      await deleteUseCase.execute(task.id);
      expect(repo.storage.containsKey(task.id), false);
      expect(notifications.cancelledTasks.contains(task.id), true);
    });
  });
}
