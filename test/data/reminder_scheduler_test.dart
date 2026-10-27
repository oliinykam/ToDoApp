import 'package:flutter_test/flutter_test.dart';
import 'package:prof_prac_todo/data/notifications/reminder_scheduler.dart';

void main() {
  group('ReminderScheduler Tests', () {
    final dueDate = DateTime.utc(2026, 10, 30, 15, 0, 0);

    test('calculateRemindAt calculates 15_min_before correctly', () {
      final remindAt = ReminderScheduler.calculateRemindAt(dueDate, '15_min_before');
      expect(remindAt, dueDate.subtract(const Duration(minutes: 15)));
    });

    test('calculateRemindAt calculates 1_hour_before correctly', () {
      final remindAt = ReminderScheduler.calculateRemindAt(dueDate, '1_hour_before');
      expect(remindAt, dueDate.subtract(const Duration(hours: 1)));
    });

    test('calculateRemindAt calculates 24_hours_before correctly', () {
      final remindAt = ReminderScheduler.calculateRemindAt(dueDate, '24_hours_before');
      expect(remindAt, dueDate.subtract(const Duration(hours: 24)));
    });

    test('calculateRemindAt returns dueDate on custom or unknown interval', () {
      final remindAt = ReminderScheduler.calculateRemindAt(dueDate, 'custom');
      expect(remindAt, dueDate);
    });
  });
}
