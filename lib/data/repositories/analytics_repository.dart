import 'dart:async';
import 'package:sqflite/sqflite.dart';

import '../local/dao/project_tag_dao.dart';
import '../local/dao/task_dao.dart';
import '../local/database/local_database.dart';

/// Repository for aggregating task completion analytics, streak calculation, and project progress.
class AnalyticsRepository {
  final TaskDao _taskDao;
  final ProjectDao _projectDao;
  final LocalDatabase _localDb;

  AnalyticsRepository({
    TaskDao? taskDao,
    ProjectDao? projectDao,
    LocalDatabase? localDb,
  })  : _taskDao = taskDao ?? TaskDao(),
        _projectDao = projectDao ?? ProjectDao(),
        _localDb = localDb ?? LocalDatabase.instance;

  Future<Database> get _database => _localDb.database;

  /// Returns a map of [DateTime] -> completed tasks count for GitHub-style heatmap.
  Future<Map<DateTime, int>> getDailyActivityMap(
    String userId, {
    int days = 365,
  }) async {
    final rawMap = await _taskDao.getDailyActivity(userId, days: days);
    final result = <DateTime, int>{};

    rawMap.forEach((dayStr, count) {
      final parsed = DateTime.tryParse(dayStr);
      if (parsed != null) {
        // Normalise to midnight date
        final dateOnly = DateTime(parsed.year, parsed.month, parsed.day);
        result[dateOnly] = count;
      }
    });

    return result;
  }

  /// Calculates the current consecutive completion streak in days.
  Future<int> getCurrentStreak(String userId) async {
    final activity = await getDailyActivityMap(userId, days: 60);
    if (activity.isEmpty) return 0;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    var checkDate = (activity[today] ?? 0) > 0 ? today : yesterday;
    if ((activity[checkDate] ?? 0) == 0) return 0;

    var streak = 0;
    while ((activity[checkDate] ?? 0) > 0) {
      streak++;
      checkDate = checkDate.subtract(const Duration(days: 1));
    }

    return streak;
  }

  /// Returns overall completion statistics: total, completed, overdue, and rate.
  Future<Map<String, dynamic>> getOverallStats(String userId) async {
    final statusCounts = await _taskDao.getStatusCounts(userId);
    final overdueTasks = await _taskDao.getOverdueTasks(userId);

    final total = statusCounts.values.fold<int>(0, (sum, count) => sum + count);
    final completed = statusCounts['completed'] ?? 0;
    final overdue = overdueTasks.length;

    final completionRate = total > 0 ? (completed / total * 100).round() : 0;

    return {
      'total': total,
      'completed': completed,
      'in_progress': statusCounts['in_progress'] ?? 0,
      'todo': statusCounts['todo'] ?? 0,
      'overdue': overdue,
      'completion_rate': completionRate,
    };
  }

  /// Returns completion statistics for each project category.
  Future<List<Map<String, dynamic>>> getProjectStats(String userId) async {
    final db = await _database;
    final projects = await _projectDao.getProjectsForUser(userId);

    final result = <Map<String, dynamic>>[];

    for (final p in projects) {
      final projectId = p['project_id'] as String;
      final rows = await db.rawQuery(
        '''
        SELECT 
          COUNT(*) AS total,
          SUM(CASE WHEN status = 'completed' THEN 1 ELSE 0 END) AS completed
        FROM tasks
        WHERE user_id = ? AND project_id = ? AND status != 'archived'
        ''',
        [userId, projectId],
      );

      final total = (rows.first['total'] as int?) ?? 0;
      final completed = (rows.first['completed'] as int?) ?? 0;
      final rate = total > 0 ? (completed / total) : 0.0;

      result.add({
        'project_id': projectId,
        'name': p['name'],
        'color_hex': p['color_hex'],
        'icon_name': p['icon_name'],
        'total': total,
        'completed': completed,
        'completion_rate': rate,
      });
    }

    return result;
  }
}
