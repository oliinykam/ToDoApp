import 'package:uuid/uuid.dart';

import '../../domain/models/task_model.dart';
import '../../domain/repositories/i_sync_notification.dart';
import '../local/dao/reminder_dao.dart';

/// Coordinates reminder database records with OS local notification alarms.
class ReminderScheduler {
  final ReminderDao _reminderDao;
  final INotificationService _notificationService;
  static const _uuid = Uuid();

  ReminderScheduler({
    ReminderDao? reminderDao,
    required INotificationService notificationService,
  })  : _reminderDao = reminderDao ?? ReminderDao(),
        _notificationService = notificationService;

  /// Reschedule all active reminders on device boot or app launch.
  Future<void> rescheduleUpcomingReminders({int windowHours = 48}) async {
    final upcoming = await _reminderDao.getUpcomingReminders(windowHours: windowHours);
    for (final r in upcoming) {
      final reminderId = r['reminder_id'] as String;
      final taskId = r['task_id'] as String;
      final taskTitle = r['task_title'] as String? ?? 'Завдання';
      final remindAtRaw = r['remind_at'] as String;
      final remindAt = DateTime.tryParse(remindAtRaw)?.toLocal();

      if (remindAt != null && remindAt.isAfter(DateTime.now())) {
        await _notificationService.scheduleReminder(
          reminderId: reminderId,
          taskId: taskId,
          taskTitle: taskTitle,
          scheduledAt: remindAt,
        );
      }
    }
  }

  /// Schedule a new reminder for [task] based on its [reminderInterval] and [dueDate].
  Future<void> scheduleForTask(TaskModel task) async {
    if (task.dueDate == null || task.reminderInterval == null) return;

    final remindAt = calculateRemindAt(task.dueDate!, task.reminderInterval!);
    if (remindAt == null || remindAt.isBefore(DateTime.now())) return;

    final reminderId = _uuid.v4();

    await _reminderDao.insertReminder({
      'reminder_id': reminderId,
      'task_id': task.id,
      'remind_at': remindAt.toUtc().toIso8601String(),
      'type': task.reminderInterval!,
      'is_triggered': 0,
    });

    await _notificationService.scheduleReminder(
      reminderId: reminderId,
      taskId: task.id,
      taskTitle: task.title,
      scheduledAt: remindAt,
    );
  }

  /// Cancel reminders for a task when it is completed, archived, or deleted.
  Future<void> cancelForTask(String taskId) async {
    final active = await _reminderDao.getActiveRemindersForTask(taskId);
    for (final r in active) {
      final reminderId = r['reminder_id'] as String;
      await _notificationService.cancelReminder(reminderId);
    }
    await _reminderDao.deleteForTask(taskId);
  }

  static DateTime? calculateRemindAt(DateTime dueDate, String interval) {
    switch (interval) {
      case '15_min_before':
        return dueDate.subtract(const Duration(minutes: 15));
      case '1_hour_before':
        return dueDate.subtract(const Duration(hours: 1));
      case '24_hours_before':
        return dueDate.subtract(const Duration(days: 1));
      default:
        return dueDate;
    }
  }
}
