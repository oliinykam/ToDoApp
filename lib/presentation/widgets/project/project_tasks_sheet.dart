import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/utils/haptic_helper.dart';
import '../../../domain/models/project_model.dart';
import '../../../domain/models/task_model.dart';
import '../../blocs/task/task_cubit.dart';
import '../../screens/task_detail/task_editor_sheet.dart';
import '../common/custom_button.dart';

class ProjectTasksSheet extends StatelessWidget {
  final ProjectModel project;
  final VoidCallback? onNavigateToTasks;

  const ProjectTasksSheet({
    super.key,
    required this.project,
    this.onNavigateToTasks,
  });

  static Future<void> show(
    BuildContext context, {
    required ProjectModel project,
    VoidCallback? onNavigateToTasks,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppDimensions.radiusXl)),
      ),
      builder: (_) => ProjectTasksSheet(
        project: project,
        onNavigateToTasks: onNavigateToTasks,
      ),
    );
  }

  Color _parseColor(String? hex) {
    if (hex == null || hex.isEmpty) return AppColors.primary;
    try {
      final clean = hex.replaceAll('#', '');
      return Color(int.parse('FF$clean', radix: 16));
    } catch (_) {
      return AppColors.primary;
    }
  }

  String _getPriorityLabel(String priority) {
    switch (priority.toLowerCase()) {
      case 'critical':
        return 'Критичний';
      case 'high':
        return 'Високий';
      case 'low':
        return 'Низький';
      case 'medium':
      default:
        return 'Середній';
    }
  }

  @override
  Widget build(BuildContext context) {
    final taskCubit = context.watch<TaskCubit>();
    final allTasks = taskCubit.state.tasks;
    final projectTasks = allTasks.where((t) => t.projectId == project.id).toList();

    final totalTasks = projectTasks.length;
    final completedTasks = projectTasks.where((t) => t.isCompleted).length;
    final progress = totalTasks == 0 ? 0.0 : completedTasks / totalTasks;
    final pColor = _parseColor(project.colorHex);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      expand: false,
      builder: (context, scrollController) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppDimensions.sm),
                    decoration: BoxDecoration(
                      color: pColor.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.folder_rounded, color: pColor, size: 28),
                  ),
                  const SizedBox(width: AppDimensions.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          project.name,
                          style: AppTypography.titleLarge.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$completedTasks з $totalTasks виконано',
                          style: AppTypography.bodySmall.copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: AppDimensions.md),

              // Progress bar
              ClipRRect(
                borderRadius: AppDimensions.roundedFull,
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  backgroundColor: colorScheme.outline.withValues(alpha: 0.3),
                  valueColor: AlwaysStoppedAnimation<Color>(pColor),
                ),
              ),
              const SizedBox(height: AppDimensions.lg),

              Text(
                'Завдання категорії ($totalTasks)',
                style: AppTypography.labelLarge.copyWith(color: colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: AppDimensions.sm),

              // List or Empty View
              Expanded(
                child: projectTasks.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.assignment_outlined, size: 48, color: colorScheme.onSurfaceVariant),
                            const SizedBox(height: AppDimensions.md),
                            Text(
                              'У цій категорії ще немає завдань',
                              style: AppTypography.titleMedium.copyWith(color: colorScheme.onSurfaceVariant),
                            ),
                            const SizedBox(height: AppDimensions.sm),
                            Text(
                              'Натисніть кнопку нижче, щоб додати перше завдання',
                              style: AppTypography.bodySmall.copyWith(color: colorScheme.onSurfaceVariant),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        controller: scrollController,
                        itemCount: projectTasks.length,
                        separatorBuilder: (_, __) => Divider(height: 1, color: colorScheme.outline),
                        itemBuilder: (context, index) {
                          final task = projectTasks[index];
                          final priorityColor = AppColors.getPriorityColor(task.priority, isDark: isDark);
                          final priorityBg = AppColors.getPriorityBgColor(task.priority, isDark: isDark);

                          return InkWell(
                            borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
                            onTap: () {
                              HapticHelper.light();
                              TaskEditorSheet.show(context, task: task);
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: AppDimensions.sm + 2,
                                horizontal: AppDimensions.xs,
                              ),
                              child: Row(
                                children: [
                                  // Checkbox
                                  GestureDetector(
                                    onTap: () {
                                      HapticHelper.medium();
                                      taskCubit.toggleTaskCompletion(task.id);
                                    },
                                    child: Container(
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: task.isCompleted ? AppColors.completed : Colors.transparent,
                                        border: Border.all(
                                          color: task.isCompleted ? AppColors.completed : colorScheme.outline,
                                          width: 2,
                                        ),
                                      ),
                                      child: task.isCompleted
                                          ? const Icon(Icons.check, size: 16, color: Colors.white)
                                          : null,
                                    ),
                                  ),
                                  const SizedBox(width: AppDimensions.md),

                                  // Title & Due date
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          task.title,
                                          style: AppTypography.bodyMedium.copyWith(
                                            decoration: task.isCompleted
                                                ? TextDecoration.lineThrough
                                                : TextDecoration.none,
                                            color: task.isCompleted
                                                ? colorScheme.onSurfaceVariant
                                                : colorScheme.onSurface,
                                            fontWeight: task.isCompleted
                                                ? FontWeight.normal
                                                : FontWeight.w500,
                                          ),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        if (task.dueDate != null) ...[
                                          const SizedBox(height: 2),
                                          Row(
                                            children: [
                                              Icon(
                                                Icons.access_time_rounded,
                                                size: 13,
                                                color: task.isOverdue
                                                    ? AppColors.overdue
                                                    : colorScheme.onSurfaceVariant,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                DateFormatter.formatDeadline(task.dueDate),
                                                style: AppTypography.bodySmall.copyWith(
                                                  fontSize: 12,
                                                  color: task.isOverdue
                                                      ? AppColors.overdue
                                                      : colorScheme.onSurfaceVariant,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),

                                  // Priority pill
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: priorityBg,
                                      borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                                    ),
                                    child: Text(
                                      _getPriorityLabel(task.priority),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: priorityColor,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(Icons.chevron_right, size: 18, color: colorScheme.onSurfaceVariant),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),

              const SizedBox(height: AppDimensions.md),

              // Bottom Actions
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: AppDimensions.md),
                  child: Row(
                    children: [
                      Expanded(
                        child: CustomButton(
                          label: 'Нове завдання',
                          icon: Icons.add,
                          onPressed: () {
                            HapticHelper.medium();
                            TaskEditorSheet.show(
                              context,
                              initialProjectId: project.id,
                            );
                          },
                        ),
                      ),
                      if (onNavigateToTasks != null) ...[
                        const SizedBox(width: AppDimensions.sm),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppDimensions.md,
                              vertical: 14,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
                            ),
                          ),
                          onPressed: () {
                            HapticHelper.selection();
                            context.read<TaskCubit>().setProjectFilter(project.id);
                            Navigator.of(context).pop();
                            onNavigateToTasks?.call();
                          },
                          icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                          label: const Text('На головну'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
