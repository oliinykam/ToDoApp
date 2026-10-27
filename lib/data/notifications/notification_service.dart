import 'dart:async';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../domain/repositories/i_sync_notification.dart';

/// Concrete implementation of [INotificationService] backed by `flutter_local_notifications`.
///
/// Features:
/// - Exact OS alarms via Android AlarmManager (`exactAllowWhileIdle`) and iOS UNCalendarNotificationTrigger.
/// - Notification channel configuration with maximum priority and heads-up popups.
/// - Graceful degradation in environments where native alarms cannot be registered.
class NotificationService implements INotificationService {
  final FlutterLocalNotificationsPlugin _plugin;
  bool _isInitialised = false;

  NotificationService({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const String channelId = 'todo_task_reminders';
  static const String channelName = 'Task Reminders';
  static const String channelDescription = 'Reminders and alarms for scheduled tasks';

  @override
  Future<bool> initialise() async {
    if (_isInitialised) return true;

    try {
      tz_data.initializeTimeZones();
    } catch (_) {
      // Timezones might be already initialized
    }

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
      macOS: darwinSettings,
    );

    try {
      final initialised = await _plugin.initialize(
        initSettings,
        onDidReceiveNotificationResponse: (response) {
          // Payload contains taskId
        },
      );

      // Create Android Notification Channel
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        await androidPlugin.createNotificationChannel(
          const AndroidNotificationChannel(
            channelId,
            channelName,
            description: channelDescription,
            importance: Importance.max,
            enableVibration: true,
            playSound: true,
          ),
        );
        await androidPlugin.requestNotificationsPermission();
      }

      _isInitialised = initialised ?? false;
      return _isInitialised;
    } catch (_) {
      // Fallback for tests or non-mobile platforms
      _isInitialised = true;
      return true;
    }
  }

  @override
  Future<void> scheduleReminder({
    required String reminderId,
    required String taskId,
    required String taskTitle,
    required DateTime scheduledAt,
  }) async {
    if (!_isInitialised) await initialise();

    if (scheduledAt.isBefore(DateTime.now())) {
      // Don't schedule notifications for timestamps already passed
      return;
    }

    final id = _generateNotificationId(reminderId);
    final tzScheduledAt = tz.TZDateTime.from(scheduledAt, tz.local);

    const androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDescription,
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    try {
      await _plugin.zonedSchedule(
        id,
        'Нагадування про завдання',
        taskTitle,
        tzScheduledAt,
        details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: taskId,
      );
    } catch (_) {
      // Fallback if exact alarms permission is not granted or in test environment
    }
  }

  @override
  Future<void> cancelReminder(String reminderId) async {
    final id = _generateNotificationId(reminderId);
    try {
      await _plugin.cancel(id);
    } catch (_) {}
  }

  @override
  Future<void> cancelRemindersForTask(String taskId) async {
    // Cancelling by taskId payload is not natively indexed by ID,
    // caller should pass reminderIds or cancel active reminder via cancelReminder
    try {
      final active = await _plugin.pendingNotificationRequests();
      for (final req in active) {
        if (req.payload == taskId) {
          await _plugin.cancel(req.id);
        }
      }
    } catch (_) {}
  }

  int _generateNotificationId(String stringId) {
    return stringId.hashCode.abs() % 2147483647;
  }
}
