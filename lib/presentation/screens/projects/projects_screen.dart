import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/utils/haptic_helper.dart';
import '../../../domain/models/project_model.dart';
import '../../blocs/project/project_cubit.dart';
import '../../blocs/task/task_cubit.dart';
import '../../widgets/common/custom_button.dart';
import '../../widgets/common/custom_text_field.dart';
import '../../widgets/common/empty_state_view.dart';
import '../../widgets/project/project_tasks_sheet.dart';
import '../task_detail/task_editor_sheet.dart';

class ProjectsScreen extends StatefulWidget {
  final VoidCallback? onNavigateToTasks;

  const ProjectsScreen({super.key, this.onNavigateToTasks});

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  final Set<String> _expandedProjectIds = {};

  void _toggleExpand(String projectId) {
    HapticHelper.light();
    setState(() {
      if (_expandedProjectIds.contains(projectId)) {
        _expandedProjectIds.remove(projectId);
      } else {
        _expandedProjectIds.add(projectId);
      }
    });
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

  Color _getPriorityColor(String priority) {
    switch (priority.toLowerCase()) {
      case 'critical':
        return AppColors.priorityCritical;
      case 'high':
        return AppColors.priorityHigh;
      case 'low':
        return AppColors.priorityLow;
      case 'medium':
      default:
        return AppColors.priorityMedium;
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

  void _showAddProjectDialog(BuildContext context) {
    final nameController = TextEditingController();
    Color selectedColor = AppColors.categoryPalette.first;

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Новий проєкт'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CustomTextField(
                controller: nameController,
                labelText: 'Назва проєкту',
                hintText: 'напр., Маркетинг, Курсова...',
                autofocus: true,
              ),
              const SizedBox(height: AppDimensions.lg),
              Text('Колір іконки', style: AppTypography.labelLarge),
              const SizedBox(height: AppDimensions.sm),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final color in AppColors.categoryPalette)
                    GestureDetector(
                      onTap: () {
                        HapticHelper.light();
                        setDialogState(() => selectedColor = color);
                      },
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: selectedColor == color
                                ? Theme.of(context).colorScheme.onSurface
                                : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                        child: selectedColor == color
                            ? const Icon(Icons.check, size: 16, color: Colors.white)
                            : null,
                      ),
                    ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: const Text('Скасувати'),
            ),
            ElevatedButton(
              onPressed: () {
                final name = nameController.text.trim();
                if (name.isEmpty) return;
                HapticHelper.medium();

                final hex = '#${selectedColor.toARGB32().toRadixString(16).substring(2).toUpperCase()}';
                context.read<ProjectCubit>().addProject(
                      name: name,
                      colorHex: hex,
                    );
                Navigator.of(dialogCtx).pop();
              },
              child: const Text('Створити'),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDeleteProject(BuildContext context, ProjectModel project) {
    HapticHelper.heavy();
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Видалити проєкт?'),
        content: Text(
          'Ви дійсно хочете видалити проєкт "${project.name}"?\n\n'
          'Усі завдання залишаться у списку, але будуть збережені без прив\'язки до проєкту.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Скасувати'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.overdue,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.of(dialogCtx).pop();
              HapticHelper.heavy();
              context.read<ProjectCubit>().deleteProject(project.id);
              context.read<TaskCubit>().unassignProjectFromTasks(project.id);
              ScaffoldMessenger.of(context).clearSnackBars();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Проєкт "${project.name}" видалено'),
                  duration: const Duration(seconds: 3),
                ),
              );
            },
            child: const Text('Видалити'),
          ),
        ],
      ),
    );
  }

  void _confirmDeleteAllProjects(BuildContext context, int count) {
    HapticHelper.heavy();
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Видалити всі проєкти?'),
        content: Text(
          'Ви дійсно хочете видалити всі проєкти ($count)?\n\n'
          'Усі ваші завдання залишаться у списку, але будуть збережені без категорій.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Скасувати'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.overdue,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.of(dialogCtx).pop();
              HapticHelper.heavy();
              context.read<ProjectCubit>().deleteAllProjects();
              context.read<TaskCubit>().unassignAllProjectsFromTasks();
              ScaffoldMessenger.of(context).clearSnackBars();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Усі проєкти видалено'),
                  duration: Duration(seconds: 3),
                ),
              );
            },
            child: const Text('Видалити всі'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final projects = context.watch<ProjectCubit>().state.projects;
    final allTasks = context.watch<TaskCubit>().state.tasks;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Проєкти та категорії'),
        actions: [
          if (projects.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep_outlined),
              tooltip: 'Видалити всі проєкти',
              onPressed: () => _confirmDeleteAllProjects(context, projects.length),
            ),
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Додати проєкт',
            onPressed: () => _showAddProjectDialog(context),
          ),
        ],
      ),
      body: projects.isEmpty
          ? EmptyStateView(
              icon: Icons.folder_off_outlined,
              title: 'Немає проєктів',
              description:
                  'Усі проєкти видалено або ще не створено.\nСтворіть свій перший проєкт для зручної організації завдань!',
              actionLabel: 'Створити проєкт',
              onAction: () => _showAddProjectDialog(context),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(AppDimensions.lg),
              itemCount: projects.length,
              itemBuilder: (context, index) {
                final project = projects[index];
                final projectTasks = allTasks.where((t) => t.projectId == project.id).toList();
                final totalTasks = projectTasks.length;
                final completedTasks = projectTasks.where((t) => t.isCompleted).length;
                final progress = totalTasks == 0 ? 0.0 : completedTasks / totalTasks;
                final pColor = _parseColor(project.colorHex);
                final isExpanded = _expandedProjectIds.contains(project.id);

                return Card(
                  margin: const EdgeInsets.only(bottom: AppDimensions.md),
                  clipBehavior: Clip.antiAlias,
                  elevation: isExpanded ? 2.0 : 0.5,
                  child: InkWell(
                    onTap: () => _toggleExpand(project.id),
                    child: Padding(
                      padding: const EdgeInsets.all(AppDimensions.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Project Header Row
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(AppDimensions.sm),
                                decoration: BoxDecoration(
                                  color: pColor.withValues(alpha: 0.15),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(Icons.folder_rounded, color: pColor, size: 24),
                              ),
                              const SizedBox(width: AppDimensions.md),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(project.name, style: AppTypography.titleMedium),
                                    const SizedBox(height: 2),
                                    Text(
                                      '$completedTasks з $totalTasks виконано',
                                      style: AppTypography.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              // Delete any project
                              IconButton(
                                icon: Icon(
                                  Icons.delete_outline,
                                  size: 20,
                                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                                ),
                                tooltip: 'Видалити проєкт',
                                onPressed: () => _confirmDeleteProject(context, project),
                              ),
                              // Expand / Collapse Chevron
                              IconButton(
                                icon: Icon(
                                  isExpanded ? Icons.expand_less : Icons.expand_more,
                                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                                ),
                                tooltip: isExpanded ? 'Згорнути' : 'Розгорнути завдання',
                                onPressed: () => _toggleExpand(project.id),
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
                              backgroundColor: Theme.of(context).colorScheme.outline.withValues(alpha: 0.3),
                              valueColor: AlwaysStoppedAnimation<Color>(pColor),
                            ),
                          ),

                          // Short Task List (Expanded)
                          AnimatedSize(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeInOut,
                            child: !isExpanded
                                ? const SizedBox.shrink()
                                : Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const SizedBox(height: AppDimensions.md),
                                      Divider(height: 1, color: Theme.of(context).colorScheme.outline),
                                      const SizedBox(height: AppDimensions.sm),

                                      // Section title with shortcut to full modal sheet
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            'Короткий список ($totalTasks)',
                                            style: AppTypography.labelLarge.copyWith(
                                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          TextButton.icon(
                                            style: TextButton.styleFrom(
                                              visualDensity: VisualDensity.compact,
                                              padding: const EdgeInsets.symmetric(horizontal: 6),
                                            ),
                                            icon: const Icon(Icons.open_in_new_rounded, size: 14),
                                            label: const Text('Шторка', style: TextStyle(fontSize: 12)),
                                            onPressed: () {
                                              HapticHelper.light();
                                              ProjectTasksSheet.show(
                                                context,
                                                project: project,
                                                onNavigateToTasks: widget.onNavigateToTasks,
                                              );
                                            },
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: AppDimensions.xs),

                                      // Tasks or empty state
                                      if (projectTasks.isEmpty)
                                        Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.all(AppDimensions.md),
                                          decoration: BoxDecoration(
                                            color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                                            borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
                                          ),
                                          child: Row(
                                            children: [
                                              Icon(
                                                Icons.assignment_outlined,
                                                size: 20,
                                                color: Theme.of(context).colorScheme.onSurfaceVariant,
                                              ),
                                              const SizedBox(width: AppDimensions.sm),
                                              Expanded(
                                                child: Text(
                                                  'У цьому проєкті ще немає завдань',
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                                                  ),
                                                ),
                                              ),
                                              TextButton(
                                                onPressed: () {
                                                  HapticHelper.light();
                                                  TaskEditorSheet.show(context, initialProjectId: project.id);
                                                },
                                                child: const Text('+ Додати', style: TextStyle(fontSize: 12)),
                                              ),
                                            ],
                                          ),
                                        )
                                      else
                                        Column(
                                          children: [
                                            for (final task in projectTasks)
                                              _ProjectTaskItem(
                                                task: task,
                                                priorityLabel: _getPriorityLabel(task.priority),
                                                priorityColor: _getPriorityColor(task.priority),
                                                onToggleCompletion: () {
                                                  HapticHelper.medium();
                                                  context.read<TaskCubit>().toggleTaskCompletion(task.id);
                                                },
                                                onTapTask: () {
                                                  HapticHelper.light();
                                                  TaskEditorSheet.show(context, task: task);
                                                },
                                              ),
                                          ],
                                        ),

                                      const SizedBox(height: AppDimensions.sm),

                                      // Bottom actions in expanded card
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          TextButton.icon(
                                            style: TextButton.styleFrom(
                                              visualDensity: VisualDensity.compact,
                                            ),
                                            icon: const Icon(Icons.add, size: 16),
                                            label: const Text('Додати завдання'),
                                            onPressed: () {
                                              HapticHelper.medium();
                                              TaskEditorSheet.show(context, initialProjectId: project.id);
                                            },
                                          ),
                                          if (widget.onNavigateToTasks != null)
                                            TextButton.icon(
                                              style: TextButton.styleFrom(
                                                visualDensity: VisualDensity.compact,
                                              ),
                                              icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                                              label: const Text('На головну'),
                                              onPressed: () {
                                                HapticHelper.selection();
                                                context.read<TaskCubit>().setProjectFilter(project.id);
                                                widget.onNavigateToTasks?.call();
                                              },
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppDimensions.lg),
          child: CustomButton(
            label: 'Створити новий проєкт',
            icon: Icons.add,
            onPressed: () => _showAddProjectDialog(context),
          ),
        ),
      ),
    );
  }
}

class _ProjectTaskItem extends StatelessWidget {
  final dynamic task;
  final String priorityLabel;
  final Color priorityColor;
  final VoidCallback onToggleCompletion;
  final VoidCallback onTapTask;

  const _ProjectTaskItem({
    required this.task,
    required this.priorityLabel,
    required this.priorityColor,
    required this.onToggleCompletion,
    required this.onTapTask,
  });

  @override
  Widget build(BuildContext context) {
    final isDone = task.isCompleted as bool;
    final colorScheme = Theme.of(context).colorScheme;

    return InkWell(
      borderRadius: BorderRadius.circular(AppDimensions.radiusSm),
      onTap: onTapTask,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Row(
          children: [
            GestureDetector(
              onTap: onToggleCompletion,
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDone ? AppColors.completed : Colors.transparent,
                  border: Border.all(
                    color: isDone ? AppColors.completed : colorScheme.outline,
                    width: 1.8,
                  ),
                ),
                child: isDone
                    ? const Icon(Icons.check, size: 13, color: Colors.white)
                    : null,
              ),
            ),
            const SizedBox(width: AppDimensions.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.title as String,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: isDone ? FontWeight.normal : FontWeight.w500,
                      decoration: isDone ? TextDecoration.lineThrough : null,
                      color: isDone ? colorScheme.onSurfaceVariant : colorScheme.onSurface,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (task.dueDate != null) ...[
                    const SizedBox(height: 1),
                    Row(
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 11,
                          color: task.isOverdue as bool
                              ? AppColors.overdue
                              : colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          DateFormatter.formatDeadline(task.dueDate as DateTime?),
                          style: TextStyle(
                            fontSize: 11,
                            color: task.isOverdue as bool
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
            const SizedBox(width: AppDimensions.xs),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: priorityColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
              ),
              child: Text(
                priorityLabel,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: priorityColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
