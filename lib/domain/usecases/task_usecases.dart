import 'package:uuid/uuid.dart';
import '../models/task_model.dart';
import '../models/subtask_model.dart';
import '../repositories/i_task_repository.dart';
import '../repositories/i_sync_notification.dart';
import '../observers/task_observer.dart';
import 'validation_engine.dart';

const _uuid = Uuid();

// ─── CreateTaskUseCase ────────────────────────────────────────────────────────

/// Creates a new task and marks it for cloud sync.
///
/// Normalises [dueDate] to UTC; validates title and priority before persisting.
class CreateTaskUseCase {
  final ITaskRepository _repo;
  final INotificationService _notifications;

  const CreateTaskUseCase({
    required ITaskRepository repo,
    required INotificationService notifications,
  })  : _repo = repo,
        _notifications = notifications;

  /// Throws [ArgumentError] on validation failure.
  Future<TaskModel> execute({
    required String userId,
    required String title,
    String? description,
    String priority = 'medium',
    String? projectId,
    String? projectName,
    String? projectColorHex,
    DateTime? dueDate,
    String? reminderInterval,
    List<SubtaskModel> subtasks = const [],
    bool isPinned = false,
  }) async {
    // Validate
    final titleError = ValidationEngine.validateTitle(title);
    if (titleError != null) throw ArgumentError(titleError);
    final priorityError = ValidationEngine.validatePriority(priority);
    if (priorityError != null) throw ArgumentError(priorityError);

    // Normalise dueDate to UTC
    final dueDateUtc = dueDate?.toUtc();

    final task = TaskModel(
      id: _uuid.v4(),
      title: title.trim(),
      description: description?.trim(),
      priority: priority,
      status: 'todo',
      dueDate: dueDateUtc,
      isPinned: isPinned,
      projectId: projectId,
      projectName: projectName,
      projectColorHex: projectColorHex,
      subtasks: subtasks,
      reminderInterval: reminderInterval,
      syncStatus: 'pending',
      createdAt: DateTime.now().toUtc(),
      updatedAt: DateTime.now().toUtc(),
    );

    await _repo.saveTask(task);

    // Notify GoF Observers about task creation
    TaskEventPublisher.instance.notify(
      TaskEvent(type: TaskLifecycleEvent.created, task: task),
    );

    // Schedule local notification if reminder is set
    if (reminderInterval != null && dueDateUtc != null) {
      final remindAt = _calcRemindAt(dueDateUtc, reminderInterval);
      if (remindAt != null && remindAt.isAfter(DateTime.now())) {
        await _notifications.scheduleReminder(
          reminderId: _uuid.v4(),
          taskId: task.id,
          taskTitle: task.title,
          scheduledAt: remindAt,
        );
      }
    }

    return task;
  }

  DateTime? _calcRemindAt(DateTime dueDate, String interval) {
    return switch (interval) {
      '15_min_before'   => dueDate.subtract(const Duration(minutes: 15)),
      '1_hour_before'   => dueDate.subtract(const Duration(hours: 1)),
      '24_hours_before' => dueDate.subtract(const Duration(hours: 24)),
      _ => null,
    };
  }
}

// ─── UpdateTaskUseCase ────────────────────────────────────────────────────────

/// Updates an existing task. Reschedules notifications when [dueDate] changes.
class UpdateTaskUseCase {
  final ITaskRepository _repo;
  final INotificationService _notifications;

  const UpdateTaskUseCase({
    required ITaskRepository repo,
    required INotificationService notifications,
  })  : _repo = repo,
        _notifications = notifications;

  Future<TaskModel> execute(TaskModel updated) async {
    final titleError = ValidationEngine.validateTitle(updated.title);
    if (titleError != null) throw ArgumentError(titleError);

    final task = updated.copyWith(
      syncStatus: 'pending',
      updatedAt: DateTime.now().toUtc(),
    );

    await _repo.updateTask(task);

    // Cancel existing notifications and re-schedule if needed.
    await _notifications.cancelRemindersForTask(task.id);
    if (task.reminderInterval != null && task.dueDate != null) {
      final interval = task.reminderInterval!;
      final remindAt = switch (interval) {
        '15_min_before'   => task.dueDate!.subtract(const Duration(minutes: 15)),
        '1_hour_before'   => task.dueDate!.subtract(const Duration(hours: 1)),
        '24_hours_before' => task.dueDate!.subtract(const Duration(hours: 24)),
        _ => null,
      };
      if (remindAt != null && remindAt.isAfter(DateTime.now())) {
        await _notifications.scheduleReminder(
          reminderId: _uuid.v4(),
          taskId: task.id,
          taskTitle: task.title,
          scheduledAt: remindAt,
        );
      }
    }

    TaskEventPublisher.instance.notify(
      TaskEvent(type: TaskLifecycleEvent.updated, task: task),
    );

    return task;
  }
}

// ─── DeleteTaskUseCase ────────────────────────────────────────────────────────

/// Deletes a task and cancels all its associated notifications.
class DeleteTaskUseCase {
  final ITaskRepository _repo;
  final INotificationService _notifications;

  const DeleteTaskUseCase({
    required ITaskRepository repo,
    required INotificationService notifications,
  })  : _repo = repo,
        _notifications = notifications;

  Future<void> execute(String taskId) async {
    TaskModel? existing;
    try {
      existing = await _repo.getTaskById(taskId);
    } catch (_) {}

    await _notifications.cancelRemindersForTask(taskId);
    await _repo.deleteTask(taskId);

    TaskEventPublisher.instance.notify(
      TaskEvent(
        type: TaskLifecycleEvent.deleted,
        task: existing ?? TaskModel(id: taskId, title: ''),
      ),
    );
  }
}

// ─── CompleteTaskUseCase ──────────────────────────────────────────────────────

/// Marks a task as completed. Cancels all notifications automatically.
class CompleteTaskUseCase {
  final ITaskRepository _repo;
  final INotificationService _notifications;

  const CompleteTaskUseCase({
    required ITaskRepository repo,
    required INotificationService notifications,
  })  : _repo = repo,
        _notifications = notifications;

  Future<TaskModel> execute(TaskModel task) async {
    final completed = task.copyWith(
      status: 'completed',
      completedAt: DateTime.now().toUtc(),
      syncStatus: 'pending',
      updatedAt: DateTime.now().toUtc(),
    );
    await _repo.updateTask(completed);
    await _notifications.cancelRemindersForTask(task.id);

    // Notify GoF Observers about task completion (gamification, streak, audit)
    TaskEventPublisher.instance.notify(
      TaskEvent(type: TaskLifecycleEvent.completed, task: completed),
    );

    return completed;
  }
}

// ─── ArchiveTaskUseCase ───────────────────────────────────────────────────────

/// Archives a task (Improvement P3). Cancels notifications.
class ArchiveTaskUseCase {
  final ITaskRepository _repo;
  final INotificationService _notifications;

  const ArchiveTaskUseCase({
    required ITaskRepository repo,
    required INotificationService notifications,
  })  : _repo = repo,
        _notifications = notifications;

  Future<TaskModel> execute(TaskModel task) async {
    final archived = task.copyWith(
      status: 'archived',
      syncStatus: 'pending',
      updatedAt: DateTime.now().toUtc(),
    );
    await _repo.updateTask(archived);
    await _notifications.cancelRemindersForTask(task.id);
    return archived;
  }
}

// ─── RestoreTaskUseCase ───────────────────────────────────────────────────────

/// Restores an archived task back to 'todo' (Improvement P3).
class RestoreTaskUseCase {
  final ITaskRepository _repo;

  const RestoreTaskUseCase({required ITaskRepository repo}) : _repo = repo;

  Future<TaskModel> execute(TaskModel task) async {
    final restored = task.copyWith(
      status: 'todo',
      syncStatus: 'pending',
      updatedAt: DateTime.now().toUtc(),
    );
    // Use clearCompletedAt flag if your copyWith supports it
    await _repo.updateTask(restored);
    TaskEventPublisher.instance.notify(
      TaskEvent(type: TaskLifecycleEvent.restored, task: restored),
    );
    return restored;
  }
}

// ─── TogglePinUseCase ─────────────────────────────────────────────────────────

/// Toggles [isPinned] on a task (Improvement P1).
class TogglePinUseCase {
  final ITaskRepository _repo;

  const TogglePinUseCase({required ITaskRepository repo}) : _repo = repo;

  Future<TaskModel> execute(TaskModel task) async {
    final toggled = task.copyWith(
      isPinned: !task.isPinned,
      syncStatus: 'pending',
      updatedAt: DateTime.now().toUtc(),
    );
    await _repo.updateTask(toggled);
    return toggled;
  }
}
