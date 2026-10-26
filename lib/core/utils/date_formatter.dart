import 'package:intl/intl.dart';

/// Utilities for human-friendly date and time formatting (Ukrainian localized).
class DateFormatter {
  DateFormatter._();

  static const List<String> _ukrainianMonths = [
    'січня', 'лютого', 'березня', 'квітня', 'травня', 'червня',
    'липня', 'серпня', 'вересня', 'жовтня', 'листопада', 'грудня',
  ];

  static const List<String> _ukrainianMonthsShort = [
    'січ.', 'лют.', 'бер.', 'квіт.', 'трав.', 'черв.',
    'лип.', 'серп.', 'вер.', 'жовт.', 'лист.', 'груд.',
  ];

  static const List<String> _ukrainianWeekdays = [
    'Понеділок', 'Вівторок', 'Середа', 'Четвер', 'Пʼятниця', 'Субота', 'Неділя',
  ];

  /// Formats date for top header (e.g., "Вівторок, 27 жовтня")
  static String formatHeaderDate(DateTime date) {
    final weekday = _ukrainianWeekdays[date.weekday - 1];
    final day = date.day;
    final month = _ukrainianMonths[date.month - 1];
    return '$weekday, $day $month';
  }

  /// Formats deadline relative to now
  static String formatDeadline(DateTime? date) {
    if (date == null) return 'Без терміну';

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final targetDate = DateTime(date.year, date.month, date.day);
    final timeStr = DateFormat('HH:mm').format(date);

    final differenceInDays = targetDate.difference(today).inDays;

    if (differenceInDays == 0) {
      return 'Сьогодні, $timeStr';
    } else if (differenceInDays == 1) {
      return 'Завтра, $timeStr';
    } else if (differenceInDays == -1) {
      return 'Вчора, $timeStr';
    } else if (differenceInDays > 1 && differenceInDays < 7) {
      final weekday = _ukrainianWeekdays[date.weekday - 1];
      return '$weekday, $timeStr';
    } else {
      final month = _ukrainianMonthsShort[date.month - 1];
      if (date.year == now.year) {
        return '${date.day} $month, $timeStr';
      }
      return '${date.day} $month ${date.year}, $timeStr';
    }
  }

  /// Checks if a task is overdue
  static bool isOverdue(DateTime? dueDate, bool isCompleted) {
    if (dueDate == null || isCompleted) return false;
    return dueDate.isBefore(DateTime.now());
  }

  /// Format short date without time
  static String formatShortDate(DateTime date) {
    final month = _ukrainianMonthsShort[date.month - 1];
    return '${date.day} $month';
  }
}
