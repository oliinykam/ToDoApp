import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/haptic_helper.dart';
import '../../blocs/project/project_cubit.dart';
import '../../blocs/task/task_cubit.dart';
import '../common/custom_button.dart';

class FilterBottomSheet extends StatelessWidget {
  const FilterBottomSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (context) => const FilterBottomSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final taskState = context.watch<TaskCubit>().state;
    final projects = context.watch<ProjectCubit>().state.projects;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Фільтри завдань', style: AppTypography.titleLarge),
                TextButton(
                  onPressed: () {
                    HapticHelper.light();
                    context.read<TaskCubit>().setPriorityFilter(null);
                    context.read<TaskCubit>().setProjectFilter(null);
                    Navigator.of(context).pop();
                  },
                  child: const Text('Скинути все'),
                ),
              ],
            ),
            const SizedBox(height: AppDimensions.md),

            // Priority Filter
            Text('Рівень важливості', style: AppTypography.labelLarge),
            const SizedBox(height: AppDimensions.sm),
            Wrap(
              spacing: 8,
              children: [
                for (final p in [
                  ('critical', 'Критичний'),
                  ('high', 'Високий'),
                  ('medium', 'Середній'),
                  ('low', 'Низький'),
                ])
                  ChoiceChip(
                    label: Text(p.$2),
                    selected: taskState.selectedPriority == p.$1,
                    onSelected: (_) {
                      HapticHelper.light();
                      context.read<TaskCubit>().setPriorityFilter(p.$1);
                    },
                  ),
              ],
            ),
            const SizedBox(height: AppDimensions.lg),

            // Project Filter
            Text('Проєкти та категорії', style: AppTypography.labelLarge),
            const SizedBox(height: AppDimensions.sm),
            Wrap(
              spacing: 8,
              children: [
                for (final proj in projects)
                  ChoiceChip(
                    label: Text(proj.name),
                    selected: taskState.selectedProjectId == proj.id,
                    onSelected: (_) {
                      HapticHelper.light();
                      context.read<TaskCubit>().setProjectFilter(proj.id);
                    },
                  ),
              ],
            ),
            const SizedBox(height: AppDimensions.xl),

            CustomButton(
              label: 'Застосувати',
              onPressed: () => Navigator.of(context).pop(),
            ),
            const SizedBox(height: AppDimensions.md),
          ],
        ),
      ),
    );
  }
}
