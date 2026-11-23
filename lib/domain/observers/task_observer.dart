import '../models/task_model.dart';
import '../repositories/i_sync_notification.dart';

/// Види подій життєвого циклу завдань (GoF Observer Pattern).
enum TaskLifecycleEvent {
  created,
  updated,
  completed,
  deleted,
  restored,
}

/// Об'єкт події, що передається усім зареєстрованим підписникам.
class TaskEvent {
  final TaskLifecycleEvent type;
  final TaskModel task;
  final DateTime timestamp;

  TaskEvent({
    required this.type,
    required this.task,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now().toUtc();
}

/// Базовий інтерфейс спостерігача (Observer).
abstract class TaskObserver {
  String get name;
  void onTaskEvent(TaskEvent event);
}

/// Видавець / Суб'єкт спостереження (Subject / Publisher).
/// Забезпечує підписку, відписку та широкомовне сповіщення слухачів.
class TaskEventPublisher {
  static final TaskEventPublisher instance = TaskEventPublisher._();
  TaskEventPublisher._();

  final List<TaskObserver> _observers = [];

  List<TaskObserver> get observers => List.unmodifiable(_observers);

  /// Підписка спостерігача на події
  void subscribe(TaskObserver observer) {
    if (!_observers.contains(observer)) {
      _observers.add(observer);
    }
  }

  /// Відписка спостерігача
  void unsubscribe(TaskObserver observer) {
    _observers.remove(observer);
  }

  /// Сповіщення всіх підписників про подію
  void notify(TaskEvent event) {
    for (final observer in List<TaskObserver>.from(_observers)) {
      observer.onTaskEvent(event);
    }
  }

  /// Очищення підписників (для юніт-тестів)
  void resetForTesting() {
    _observers.clear();
  }
}

/// 1. Конкретний спостерігач: Керування системними нагадуваннями (AlarmManager/APNs).
class ReminderTaskObserver implements TaskObserver {
  final INotificationService notificationService;

  ReminderTaskObserver(this.notificationService);

  @override
  String get name => 'ReminderTaskObserver';

  @override
  void onTaskEvent(TaskEvent event) {
    switch (event.type) {
      case TaskLifecycleEvent.completed:
      case TaskLifecycleEvent.deleted:
        notificationService.cancelRemindersForTask(event.task.id);
        break;

      case TaskLifecycleEvent.created:
      case TaskLifecycleEvent.restored:
      case TaskLifecycleEvent.updated:
        if (event.type == TaskLifecycleEvent.updated) {
          notificationService.cancelRemindersForTask(event.task.id);
        }
        if (!event.task.isCompleted &&
            event.task.reminderInterval != null &&
            event.task.dueDate != null) {
          final remindAt = _calcRemindAt(event.task.dueDate!, event.task.reminderInterval!);
          if (remindAt.isAfter(DateTime.now())) {
            notificationService.scheduleReminder(
              reminderId: 'rem-${event.task.id}',
              taskId: event.task.id,
              taskTitle: event.task.title,
              scheduledAt: remindAt,
            );
          }
        }
        break;
    }
  }

  DateTime _calcRemindAt(DateTime dueDate, String interval) {
    switch (interval) {
      case '15_min_before':
        return dueDate.subtract(const Duration(minutes: 15));
      case '1_hour_before':
        return dueDate.subtract(const Duration(hours: 1));
      case '24_hours_before':
        return dueDate.subtract(const Duration(hours: 24));
      default:
        return dueDate;
    }
  }
}

/// 2. Конкретний спостерігач: Модуль гейміфікації та обліку стріків продуктивності.
class StreakGamificationObserver implements TaskObserver {
  int _completedCount = 0;
  int _activeStreak = 0;

  int get completedCount => _completedCount;
  int get activeStreak => _activeStreak;

  @override
  String get name => 'StreakGamificationObserver';

  @override
  void onTaskEvent(TaskEvent event) {
    if (event.type == TaskLifecycleEvent.completed) {
      _completedCount++;
      _activeStreak++;
    } else if (event.type == TaskLifecycleEvent.restored) {
      if (_completedCount > 0) _completedCount--;
      if (_activeStreak > 0) _activeStreak--;
    }
  }
}

/// Модель запису аудиту
class AuditLogRecord {
  final TaskLifecycleEvent event;
  final String taskId;
  final String taskTitle;
  final DateTime timestamp;

  AuditLogRecord({
    required this.event,
    required this.taskId,
    required this.taskTitle,
    required this.timestamp,
  });
}

/// 3. Конкретний спостерігач: Журнал аудиту та відстеження дій користувача.
class AuditLogObserver implements TaskObserver {
  final List<AuditLogRecord> history = [];

  @override
  String get name => 'AuditLogObserver';

  @override
  void onTaskEvent(TaskEvent event) {
    history.add(AuditLogRecord(
      event: event.type,
      taskId: event.task.id,
      taskTitle: event.task.title,
      timestamp: event.timestamp,
    ));
  }
}
