import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/haptic_helper.dart';
import '../../blocs/task/task_cubit.dart';

class SortBottomSheet extends StatelessWidget {
  const SortBottomSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (context) => const SortBottomSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentSort = context.watch<TaskCubit>().state.sortBy;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Сортувати завдання', style: AppTypography.titleLarge),
            const SizedBox(height: AppDimensions.md),
            _SortOptionTile(
              title: 'За терміном виконання (від найближчих)',
              icon: Icons.access_time_rounded,
              selected: currentSort == TaskSortOption.byDeadline,
              onTap: () {
                context.read<TaskCubit>().setSortOption(TaskSortOption.byDeadline);
                Navigator.of(context).pop();
              },
            ),
            _SortOptionTile(
              title: 'За рівнем важливості (від критичного)',
              icon: Icons.priority_high_rounded,
              selected: currentSort == TaskSortOption.byPriority,
              onTap: () {
                context.read<TaskCubit>().setSortOption(TaskSortOption.byPriority);
                Navigator.of(context).pop();
              },
            ),
            _SortOptionTile(
              title: 'За алфавітом (А-Я)',
              icon: Icons.sort_by_alpha_rounded,
              selected: currentSort == TaskSortOption.alphabetical,
              onTap: () {
                context.read<TaskCubit>().setSortOption(TaskSortOption.alphabetical);
                Navigator.of(context).pop();
              },
            ),
            _SortOptionTile(
              title: 'За часом додавання (спочатку нові)',
              icon: Icons.history_rounded,
              selected: currentSort == TaskSortOption.newestFirst,
              onTap: () {
                context.read<TaskCubit>().setSortOption(TaskSortOption.newestFirst);
                Navigator.of(context).pop();
              },
            ),
            _SortOptionTile(
              title: 'Розумне сортування (Smart Sort)',
              icon: Icons.auto_awesome_rounded,
              selected: currentSort == TaskSortOption.smart,
              onTap: () {
                context.read<TaskCubit>().setSortOption(TaskSortOption.smart);
                Navigator.of(context).pop();
              },
            ),
            const SizedBox(height: AppDimensions.lg),
          ],
        ),
      ),
    );
  }
}

class _SortOptionTile extends StatelessWidget {
  final String title;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _SortOptionTile({
    required this.title,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, size: 22),
      title: Text(title, style: AppTypography.bodyLarge),
      trailing: selected ? Icon(Icons.check, color: Theme.of(context).colorScheme.primary) : null,
      shape: RoundedRectangleBorder(borderRadius: AppDimensions.roundedMd),
      onTap: () {
        HapticHelper.light();
        onTap();
      },
    );
  }
}
