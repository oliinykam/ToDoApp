import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/haptic_helper.dart';
import '../../../domain/models/task_model.dart';
import 'deadline_badge.dart';
import 'priority_badge.dart';
import 'subtask_progress_bar.dart';
import 'task_checkbox.dart';

class TaskCard extends StatelessWidget {
  final TaskModel task;
  final VoidCallback onTap;
  final ValueChanged<bool> onToggleComplete;
  final VoidCallback onTogglePin;
  final VoidCallback onEdit;
  final VoidCallback onReschedule;
  final VoidCallback onDelete;

  const TaskCard({
    super.key,
    required this.task,
    required this.onTap,
    required this.onToggleComplete,
    required this.onTogglePin,
    required this.onEdit,
    required this.onReschedule,
    required this.onDelete,
  });

  Color _parseColor(String? hex) {
    if (hex == null || hex.isEmpty) return AppColors.primary;
    try {
      final clean = hex.replaceAll('#', '');
      return Color(int.parse('FF$clean', radix: 16));
    } catch (_) {
      return AppColors.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg, vertical: 5),
      child: ClipRRect(
        borderRadius: AppDimensions.roundedLg,
        child: Slidable(
          key: ValueKey(task.id),

          // Swipe Right actions: Complete & Pin
          startActionPane: ActionPane(
            motion: const DrawerMotion(),
            extentRatio: 0.5,
            children: [
              SlidableAction(
                onPressed: (_) {
                  HapticHelper.medium();
                  onToggleComplete(!task.isCompleted);
                },
                backgroundColor: AppColors.completed,
                foregroundColor: Colors.white,
                icon: task.isCompleted ? Icons.undo_rounded : Icons.check_rounded,
                label: task.isCompleted ? 'Відновити' : 'Виконати',
              ),
              SlidableAction(
                onPressed: (_) {
                  HapticHelper.light();
                  onTogglePin();
                },
                backgroundColor: AppColors.star,
                foregroundColor: Colors.white,
                icon: task.isPinned ? Icons.star_outline_rounded : Icons.star_rounded,
                label: task.isPinned ? 'Відкріпити' : 'Закріпити',
              ),
            ],
          ),

          // Swipe Left actions: Edit, Reschedule, Delete
          endActionPane: ActionPane(
            motion: const DrawerMotion(),
            extentRatio: 0.65,
            children: [
              SlidableAction(
                onPressed: (_) {
                  HapticHelper.light();
                  onEdit();
                },
                backgroundColor: AppColors.priorityMedium,
                foregroundColor: Colors.white,
                icon: Icons.edit_outlined,
                label: 'Змінити',
              ),
              SlidableAction(
                onPressed: (_) {
                  HapticHelper.light();
                  onReschedule();
                },
                backgroundColor: const Color(0xFF6366F1), // Indigo
                foregroundColor: Colors.white,
                icon: Icons.event_repeat,
                label: 'Дедлайн',
              ),
              SlidableAction(
                onPressed: (_) {
                  HapticHelper.heavy();
                  onDelete();
                },
                backgroundColor: AppColors.priorityCritical,
                foregroundColor: Colors.white,
                icon: Icons.delete_outline,
                label: 'Видалити',
              ),
            ],
          ),

          child: InkWell(
            onTap: () {
              HapticHelper.light();
              onTap();
            },
            child: Container(
              decoration: BoxDecoration(
                color: task.isCompleted
                    ? colorScheme.surfaceContainerHighest.withValues(alpha: 0.6)
                    : colorScheme.surface,
                borderRadius: AppDimensions.roundedLg,
                border: Border.all(
                  color: task.isPinned
                      ? AppColors.star.withValues(alpha: 0.5)
                      : (task.isOverdue && !task.isCompleted
                          ? AppColors.overdue.withValues(alpha: 0.4)
                          : colorScheme.outline),
                  width: task.isPinned ? 1.5 : 1.0,
                ),
              ),
              padding: const EdgeInsets.all(AppDimensions.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top Row: Checkbox + Title + Star Pin Button
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: TaskCheckbox(
                          isCompleted: task.isCompleted,
                          onChanged: onToggleComplete,
                        ),
                      ),
                      const SizedBox(width: AppDimensions.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              task.title,
                              style: AppTypography.titleMedium.copyWith(
                                decoration: task.isCompleted
                                    ? TextDecoration.lineThrough
                                    : TextDecoration.none,
                                color: task.isCompleted
                                    ? colorScheme.onSurfaceVariant
                                    : colorScheme.onSurface,
                              ),
                            ),
                            if (task.description != null && task.description!.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                task.description!,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.bodySmall.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: AppDimensions.xs),
                      // Direct Star Button for Quick Pin / Unpin
                      Tooltip(
                        message: task.isPinned ? 'Відкріпити' : 'Закріпити',
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () {
                              HapticHelper.light();
                              onTogglePin();
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(4.0),
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 200),
                                transitionBuilder: (child, anim) => ScaleTransition(
                                  scale: anim,
                                  child: child,
                                ),
                                child: Icon(
                                  task.isPinned
                                      ? Icons.star_rounded
                                      : Icons.star_outline_rounded,
                                  key: ValueKey<bool>(task.isPinned),
                                  size: 22,
                                  color: task.isPinned
                                      ? AppColors.star
                                      : colorScheme.outlineVariant,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Bottom Metadata Bar: Badges, Categories & Subtasks
                  const SizedBox(height: AppDimensions.md),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      // Priority
                      PriorityBadge(priority: task.priority),

                      // Deadline
                      if (task.dueDate != null)
                        DeadlineBadge(
                          dueDate: task.dueDate,
                          isCompleted: task.isCompleted,
                        ),

                      // Checklist progress
                      if (task.totalSubtasks > 0)
                        SubtaskProgressBar(
                          total: task.totalSubtasks,
                          completed: task.completedSubtasks,
                        ),

                      // Category Pill
                      if (task.projectName != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerHighest,
                            borderRadius: AppDimensions.roundedFull,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: _parseColor(task.projectColorHex),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                task.projectName!,
                                style: AppTypography.labelSmall.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      // Tags
                      for (final tag in task.tags.take(2))
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerHighest,
                            borderRadius: AppDimensions.roundedFull,
                          ),
                          child: Text(
                            '#${tag.name}',
                            style: AppTypography.labelSmall.copyWith(
                              color: colorScheme.onSurfaceVariant,
                              fontSize: 10,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
