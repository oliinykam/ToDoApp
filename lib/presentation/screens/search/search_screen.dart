import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_typography.dart';
import '../../blocs/task/task_cubit.dart';
import '../../widgets/common/empty_state_view.dart';
import '../../widgets/task/task_card.dart';
import '../task_detail/task_editor_sheet.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      context.read<TaskCubit>().setSearchQuery(_searchController.text.trim());
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final taskCubit = context.watch<TaskCubit>();
    final results = taskCubit.state.visibleTasks;
    final query = taskCubit.state.searchQuery;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _searchController,
          autofocus: true,
          style: AppTypography.bodyLarge,
          decoration: InputDecoration(
            hintText: 'Пошук завдань, описів чи #тегів...',
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            fillColor: Colors.transparent,
            suffixIcon: query.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear, size: 20),
                    onPressed: () {
                      _searchController.clear();
                      context.read<TaskCubit>().setSearchQuery('');
                    },
                  )
                : null,
          ),
        ),
      ),
      body: query.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppDimensions.xxl),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.search,
                      size: 64,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: AppDimensions.md),
                    Text(
                      'Введіть ключове слово для швидкого пошуку завдань',
                      style: AppTypography.bodyMedium.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          : results.isEmpty
              ? const EmptyStateView(
                  icon: Icons.search_off_rounded,
                  title: 'Нічого не знайдено',
                  description: 'Спробуйте змінити запит або перевірити написання.',
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: AppDimensions.md),
                  itemCount: results.length,
                  itemBuilder: (context, index) {
                    final task = results[index];
                    return TaskCard(
                      task: task,
                      onTap: () => TaskEditorSheet.show(context, task: task),
                      onToggleComplete: (_) =>
                          taskCubit.toggleTaskCompletion(task.id),
                      onTogglePin: () => taskCubit.togglePinTask(task.id),
                      onEdit: () => TaskEditorSheet.show(context, task: task),
                      onReschedule: () {},
                      onDelete: () => taskCubit.deleteTask(task.id),
                    );
                  },
                ),
    );
  }
}
