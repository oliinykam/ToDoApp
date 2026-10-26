import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/haptic_helper.dart';
import '../../blocs/project/project_cubit.dart';
import '../../blocs/task/task_cubit.dart';
import '../../widgets/common/custom_button.dart';
import '../../widgets/common/custom_text_field.dart';

class ProjectsScreen extends StatelessWidget {
  const ProjectsScreen({super.key});

  Color _parseColor(String? hex) {
    if (hex == null || hex.isEmpty) return AppColors.primary;
    try {
      final clean = hex.replaceAll('#', '');
      return Color(int.parse('FF$clean', radix: 16));
    } catch (_) {
      return AppColors.primary;
    }
  }

  void _showAddProjectDialog(BuildContext context) {
    final nameController = TextEditingController();
    Color selectedColor = AppColors.categoryPalette.first;

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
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
                        setState(() => selectedColor = color);
                      },
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: selectedColor == color ? Colors.black : Colors.transparent,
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

  @override
  Widget build(BuildContext context) {
    final projects = context.watch<ProjectCubit>().state.projects;
    final allTasks = context.watch<TaskCubit>().state.tasks;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Проєкти та категорії'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Додати проєкт',
            onPressed: () => _showAddProjectDialog(context),
          ),
        ],
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(AppDimensions.lg),
        itemCount: projects.length,
        itemBuilder: (context, index) {
          final project = projects[index];
          final projectTasks = allTasks.where((t) => t.projectId == project.id).toList();
          final totalTasks = projectTasks.length;
          final completedTasks = projectTasks.where((t) => t.isCompleted).length;
          final progress = totalTasks == 0 ? 0.0 : completedTasks / totalTasks;
          final pColor = _parseColor(project.colorHex);

          return Card(
            margin: const EdgeInsets.only(bottom: AppDimensions.md),
            child: Padding(
              padding: const EdgeInsets.all(AppDimensions.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(AppDimensions.sm),
                        decoration: BoxDecoration(
                          color: pColor.withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.folder, color: pColor, size: 24),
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
                      if (!project.isDefault)
                        IconButton(
                          icon: const Icon(Icons.delete_outline,
                              size: 20, color: AppColors.textMuted),
                          onPressed: () {
                            HapticHelper.heavy();
                            context.read<ProjectCubit>().deleteProject(project.id);
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: AppDimensions.md),
                  ClipRRect(
                    borderRadius: AppDimensions.roundedFull,
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                      backgroundColor: AppColors.outline,
                      valueColor: AlwaysStoppedAnimation<Color>(pColor),
                    ),
                  ),
                ],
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
