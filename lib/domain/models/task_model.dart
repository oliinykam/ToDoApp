import 'subtask_model.dart';
import 'tag_model.dart';

/// Central domain entity representing a Task.
class TaskModel {
  final String id;
  final String title;
  final String? description;
  final String priority; // 'critical', 'high', 'medium', 'low'
  final String status; // 'todo', 'in_progress', 'completed', 'archived'
  final DateTime? dueDate;
  final DateTime? completedAt;
  final String recurrenceRule; // 'none', 'daily', 'weekdays', 'weekly', 'monthly'
  final bool isPinned;
  final String? projectId;
  final String? projectName;
  final String? projectColorHex;
  final List<TagModel> tags;
  final List<SubtaskModel> subtasks;
  final String? reminderInterval; // '15_min_before', '1_hour_before', '24_hours_before', 'custom'
  final String syncStatus; // 'synced', 'pending', 'conflict'
  final DateTime createdAt;
  final DateTime updatedAt;

  TaskModel({
    required this.id,
    required this.title,
    this.description,
    this.priority = 'medium',
    this.status = 'todo',
    this.dueDate,
    this.completedAt,
    this.recurrenceRule = 'none',
    this.isPinned = false,
    this.projectId,
    this.projectName,
    this.projectColorHex,
    this.tags = const [],
    this.subtasks = const [],
    this.reminderInterval,
    this.syncStatus = 'synced',
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  bool get isCompleted => status == 'completed';

  int get totalSubtasks => subtasks.length;

  int get completedSubtasks => subtasks.where((s) => s.isCompleted).length;

  double get subtasksProgress =>
      totalSubtasks == 0 ? (isCompleted ? 1.0 : 0.0) : completedSubtasks / totalSubtasks;

  bool get isOverdue =>
      dueDate != null && !isCompleted && dueDate!.isBefore(DateTime.now());

  TaskModel copyWith({
    String? id,
    String? title,
    String? description,
    String? priority,
    String? status,
    DateTime? dueDate,
    bool clearDueDate = false,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    String? recurrenceRule,
    bool? isPinned,
    String? projectId,
    bool clearProject = false,
    String? projectName,
    String? projectColorHex,
    List<TagModel>? tags,
    List<SubtaskModel>? subtasks,
    String? reminderInterval,
    bool clearReminder = false,
    String? syncStatus,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return TaskModel(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      priority: priority ?? this.priority,
      status: status ?? this.status,
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
      recurrenceRule: recurrenceRule ?? this.recurrenceRule,
      isPinned: isPinned ?? this.isPinned,
      projectId: clearProject ? null : (projectId ?? this.projectId),
      projectName: clearProject ? null : (projectName ?? this.projectName),
      projectColorHex: clearProject ? null : (projectColorHex ?? this.projectColorHex),
      tags: tags ?? this.tags,
      subtasks: subtasks ?? this.subtasks,
      reminderInterval: clearReminder ? null : (reminderInterval ?? this.reminderInterval),
      syncStatus: syncStatus ?? this.syncStatus,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }
}
