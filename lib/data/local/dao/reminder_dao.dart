import 'package:sqflite/sqflite.dart';
import '../../database/local_database.dart';
import '../../database/db_extensions.dart';

typedef ReminderRow = Map<String, dynamic>;

/// DAO for the [reminders] table.
///
/// Each reminder is linked to a task and stores the exact UTC moment
/// ([remind_at]) when the OS alarm should fire.
class ReminderDao {
  final LocalDatabase _db;

  ReminderDao({LocalDatabase? db}) : _db = db ?? LocalDatabase.instance;

  Future<Database> get _database => _db.database;

  /// Insert a new reminder record.
  Future<void> insertReminder(ReminderRow reminder) async {
    final db = await _database;
    await db.insert(
      'reminders',
      _toDbRow(reminder),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Mark a reminder as triggered (after the OS notification fires).
  Future<void> markTriggered(String reminderId) async {
    final db = await _database;
    await db.update(
      'reminders',
      {'is_triggered': 1},
      where: 'reminder_id = ?',
      whereArgs: [reminderId],
    );
  }

  /// Delete all reminders for a task (e.g. when task is completed or deleted).
  Future<void> deleteForTask(String taskId) async {
    final db = await _database;
    await db.delete('reminders', where: 'task_id = ?', whereArgs: [taskId]);
  }

  /// Delete a single reminder.
  Future<void> deleteReminder(String reminderId) async {
    final db = await _database;
    await db.delete('reminders', where: 'reminder_id = ?', whereArgs: [reminderId]);
  }

  /// Returns all untriggered reminders for a task.
  Future<List<ReminderRow>> getActiveRemindersForTask(String taskId) async {
    final db = await _database;
    return db.query(
      'reminders',
      where: 'task_id = ? AND is_triggered = 0',
      whereArgs: [taskId],
      orderBy: 'remind_at ASC',
    );
  }

  /// Returns reminders that should fire within the next [windowHours] hours.
  /// Used by [ReminderScheduler] to register OS alarms on app start.
  Future<List<ReminderRow>> getUpcomingReminders({int windowHours = 48}) async {
    final db = await _database;
    final now = DateTime.now().toUtcIso();
    final until = DateTime.now()
        .add(Duration(hours: windowHours))
        .toUtcIso();
    return db.rawQuery(
      '''
      SELECT r.*, t.title AS task_title
      FROM reminders r
      JOIN tasks t ON r.task_id = t.task_id
      WHERE r.is_triggered = 0
        AND t.status NOT IN ('completed','archived')
        AND r.remind_at >= ?
        AND r.remind_at <= ?
      ORDER BY r.remind_at ASC
      ''',
      [now, until],
    );
  }

  Map<String, dynamic> _toDbRow(ReminderRow row) {
    final r = Map<String, dynamic>.from(row);
    if (r['remind_at'] is DateTime) r['remind_at'] = (r['remind_at'] as DateTime).toUtcIso();
    if (r['created_at'] is DateTime) r['created_at'] = (r['created_at'] as DateTime).toUtcIso();
    if (r['is_triggered'] is bool) r['is_triggered'] = (r['is_triggered'] as bool) ? 1 : 0;
    return r;
  }
}
