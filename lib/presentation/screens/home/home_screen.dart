import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/utils/haptic_helper.dart';
import '../../../domain/models/task_model.dart';
import '../../blocs/auth/auth_cubit.dart';
import '../../blocs/project/project_cubit.dart';
import '../../blocs/task/task_cubit.dart';
import '../../widgets/category/category_chip.dart';
import '../../widgets/common/empty_state_view.dart';
import '../../widgets/common/sync_status_badge.dart';
import '../../widgets/task/filter_bottom_sheet.dart';
import '../../widgets/task/sort_bottom_sheet.dart';
import '../../widgets/task/task_card.dart';
import '../profile/profile_screen.dart';
import '../projects/projects_screen.dart';
import '../search/search_screen.dart';
import '../task_detail/task_editor_sheet.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentNavIndex = 0;

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthCubit, AuthState>(
      listenWhen: (prev, curr) => prev.user?.id != curr.user?.id,
      listener: (context, authState) {
        final newUserId = authState.user?.id ?? 'guest-1';
        final taskCubit = context.read<TaskCubit>();
        if (taskCubit.userId != newUserId) {
          taskCubit.switchUser(
            newUserId,
            clearPreviousData: false,
          );
        }
        context.read<ProjectCubit>().switchUser(newUserId);
      },
      child: Scaffold(
        body: IndexedStack(
          index: _currentNavIndex,
          children: [
            _TasksDashboardView(
              onNavigateToProjects: () {
                HapticHelper.selection();
                setState(() => _currentNavIndex = 1);
              },
            ),
            ProjectsScreen(
              onNavigateToTasks: () {
                HapticHelper.selection();
                setState(() => _currentNavIndex = 0);
              },
            ),
            const ProfileScreen(),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _currentNavIndex,
          onDestinationSelected: (idx) {
            HapticHelper.selection();
            setState(() => _currentNavIndex = idx);
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.check_box_outlined),
              selectedIcon: Icon(Icons.check_box),
              label: 'Завдання',
            ),
            NavigationDestination(
              icon: Icon(Icons.folder_outlined),
              selectedIcon: Icon(Icons.folder),
              label: 'Проєкти',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Профіль',
            ),
          ],
        ),
        floatingActionButton: AnimatedSwitcher(
          duration: const Duration(milliseconds: 110),
          reverseDuration: const Duration(milliseconds: 110),
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          transitionBuilder: (Widget child, Animation<double> animation) {
            return FadeTransition(
              opacity: animation,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.88, end: 1.0).animate(animation),
                child: child,
              ),
            );
          },
          child: _currentNavIndex == 0
              ? FloatingActionButton.extended(
                  key: const ValueKey('fab_new_task'),
                  onPressed: () {
                    HapticHelper.medium();
                    TaskEditorSheet.show(context);
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('Нове завдання'),
                )
              : const SizedBox.shrink(key: ValueKey('fab_empty')),
        ),
      ),
    );
  }
}

class _TasksDashboardView extends StatefulWidget {
  final VoidCallback? onNavigateToProjects;

  const _TasksDashboardView({this.onNavigateToProjects});

  @override
  State<_TasksDashboardView> createState() => _TasksDashboardViewState();
}

class _TasksDashboardViewState extends State<_TasksDashboardView> {
  bool _isManualSyncing = false;

  static String _getInitials(String? fullName, String? email) {
    if (fullName != null && fullName.trim().isNotEmpty && fullName != 'Користувач') {
      final parts = fullName.trim().split(RegExp(r'\s+'));
      if (parts.length >= 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
        return (parts[0][0] + parts[1][0]).toUpperCase();
      }
      return parts[0][0].toUpperCase();
    }
    if (email != null && email.isNotEmpty) {
      return email[0].toUpperCase();
    }
    return 'U';
  }

  void _handleDelete(BuildContext context, TaskModel task) {
    final taskCubit = context.read<TaskCubit>();
    taskCubit.deleteTask(task.id);

    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Завдання "${task.title}" видалено'),
        duration: const Duration(seconds: 4),
        action: SnackBarAction(
          label: 'Скасувати',
          textColor: AppColors.primaryLight,
          onPressed: () {
            HapticHelper.medium();
            taskCubit.undoDelete();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final taskCubit = context.watch<TaskCubit>();
    final projectCubit = context.watch<ProjectCubit>();
    final authState = context.watch<AuthCubit>().state;

    final state = taskCubit.state;
    final visibleTasks = state.visibleTasks;
    final projects = projectCubit.state.projects;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final headerDate = DateFormatter.formatHeaderDate(DateTime.now());

    return CustomScrollView(
      slivers: [
        // App Bar
        SliverAppBar(
          floating: true,
          pinned: true,
          snap: false,
          toolbarHeight: 68,
          centerTitle: false,
          titleSpacing: 8,
          backgroundColor: theme.scaffoldBackgroundColor,
          surfaceTintColor: Colors.transparent,
          leading: Padding(
            padding: const EdgeInsets.only(left: AppDimensions.lg),
            child: Center(
              child: GestureDetector(
                onTap: () {
                  HapticHelper.light();
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ProfileScreen()),
                  );
                },
                child: CircleAvatar(
                  radius: 19,
                  backgroundColor: authState.isAuthenticated
                      ? colorScheme.primaryContainer
                      : colorScheme.surfaceContainerHighest,
                  child: authState.isAuthenticated
                      ? Text(
                          _getInitials(authState.user?.fullName, authState.user?.email),
                          style: AppTypography.titleMedium.copyWith(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        )
                      : Icon(
                          Icons.person_outline_rounded,
                          size: 20,
                          color: colorScheme.onSurfaceVariant,
                        ),
                ),
              ),
            ),
          ),
          title: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                headerDate,
                style: AppTypography.bodySmall.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                'Мої завдання',
                style: AppTypography.titleLarge.copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 19,
                ),
              ),
            ],
          ),
          actions: [
            GestureDetector(
              onTap: () async {
                HapticHelper.light();
                if (!authState.isAuthenticated) {
                  ScaffoldMessenger.of(context).clearSnackBars();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Для хмарної синхронізації увійдіть у свій акаунт у Профілі'),
                      duration: Duration(seconds: 3),
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).clearSnackBars();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Синхронізація з Cloud Firestore...'),
                      duration: Duration(seconds: 1),
                    ),
                  );
                  setState(() => _isManualSyncing = true);
                  final success = await taskCubit.syncWithCloud();
                  if (mounted) {
                    setState(() => _isManualSyncing = false);
                  }
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          success
                              ? 'Дані успішно синхронізовано з хмарою!'
                              : 'Помилка синхронізації або відсутній інтернет',
                        ),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  }
                }
              },
              child: SyncStatusBadge(
                status: !authState.isAuthenticated
                    ? 'local'
                    : (_isManualSyncing
                        ? 'syncing'
                        : (state.tasks.any((t) => t.syncStatus == 'pending')
                            ? 'pending'
                            : 'synced')),
              ),
            ),
            const SizedBox(width: 2),
            IconButton(
              icon: const Icon(Icons.search, size: 22),
              tooltip: 'Пошук',
              onPressed: () {
                HapticHelper.light();
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SearchScreen()),
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.sort_rounded, size: 22),
              tooltip: 'Сортування',
              onPressed: () => SortBottomSheet.show(context),
            ),
            IconButton(
              icon: Icon(
                Icons.filter_list_rounded,
                size: 22,
                color: (state.selectedProjectId != null || state.selectedPriority != null)
                    ? colorScheme.primary
                    : null,
              ),
              tooltip: 'Фільтри',
              onPressed: () => FilterBottomSheet.show(context),
            ),
            const SizedBox(width: 8),
          ],
        ),

        // Categories horizontal scroll
        SliverToBoxAdapter(
          child: Container(
            height: 48,
            margin: const EdgeInsets.only(top: 8, bottom: 4),
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg),
              children: [
                CategoryChip(
                  label: 'Усі проєкти',
                  isSelected: state.selectedProjectId == null,
                  onTap: () => taskCubit.setProjectFilter(null),
                  count: state.totalCount,
                ),
                const SizedBox(width: 8),
                for (final project in projects) ...[
                  CategoryChip(
                    label: project.name,
                    colorHex: project.colorHex,
                    isSelected: state.selectedProjectId == project.id,
                    onTap: () => taskCubit.setProjectFilter(project.id),
                    count: state.tasks.where((t) => t.projectId == project.id).length,
                  ),
                  const SizedBox(width: 8),
                ],
                ActionChip(
                  avatar: const Icon(Icons.tune_rounded, size: 14),
                  label: const Text('Керувати...'),
                  onPressed: () {
                    HapticHelper.light();
                    widget.onNavigateToProjects?.call();
                  },
                ),
              ],
            ),
          ),
        ),

        // Quick Filter Tabs: Всі, Сьогодні, Заплановані, Виконані, Протерміновані
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppDimensions.lg,
              vertical: AppDimensions.sm,
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _TabButton(
                    label: 'Всі (${state.totalCount})',
                    isSelected: state.activeTab == TaskFilterTab.all,
                    onTap: () => taskCubit.setFilterTab(TaskFilterTab.all),
                  ),
                  const SizedBox(width: 6),
                  _TabButton(
                    label: 'Сьогодні (${state.todayCount})',
                    isSelected: state.activeTab == TaskFilterTab.today,
                    onTap: () => taskCubit.setFilterTab(TaskFilterTab.today),
                  ),
                  const SizedBox(width: 6),
                  _TabButton(
                    label: 'Заплановані',
                    isSelected: state.activeTab == TaskFilterTab.scheduled,
                    onTap: () => taskCubit.setFilterTab(TaskFilterTab.scheduled),
                  ),
                  const SizedBox(width: 6),
                  _TabButton(
                    label: 'Виконані (${state.completedCount})',
                    isSelected: state.activeTab == TaskFilterTab.completed,
                    onTap: () => taskCubit.setFilterTab(TaskFilterTab.completed),
                  ),
                  const SizedBox(width: 6),
                  _TabButton(
                    label: 'Протерміновані',
                    isSelected: state.activeTab == TaskFilterTab.overdue,
                    badgeCount: state.overdueCount,
                    isAlert: true,
                    onTap: () => taskCubit.setFilterTab(TaskFilterTab.overdue),
                  ),
                ],
              ),
            ),
          ),
        ),

        // Task Items or Empty State
        if (visibleTasks.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyStateView(
              icon: state.activeTab == TaskFilterTab.completed
                  ? Icons.task_alt_rounded
                  : Icons.checklist_rtl_rounded,
              title: state.activeTab == TaskFilterTab.completed
                  ? 'Немає виконаних завдань'
                  : 'Список порожній',
              description: state.activeTab == TaskFilterTab.completed
                  ? 'Виконані завдання зʼявляться тут після відмітки.'
                  : 'Чудовий час, щоб запланувати нову важливу задачу!',
              actionLabel: state.activeTab == TaskFilterTab.completed
                  ? null
                  : 'Додати перше завдання',
              onAction: state.activeTab == TaskFilterTab.completed
                  ? null
                  : () => TaskEditorSheet.show(context),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.only(top: 4, bottom: 88),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final task = visibleTasks[index];
                  return TaskCard(
                    key: ValueKey(task.id),
                    task: task,
                    onTap: () => TaskEditorSheet.show(context, task: task),
                    onToggleComplete: (_) =>
                        taskCubit.toggleTaskCompletion(task.id),
                    onTogglePin: () => taskCubit.togglePinTask(task.id),
                    onEdit: () => TaskEditorSheet.show(context, task: task),
                    onReschedule: () {
                      final tomorrow = DateTime.now().add(const Duration(days: 1));
                      taskCubit.rescheduleTask(task.id, tomorrow);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Дедлайн перенесено на завтра')),
                      );
                    },
                    onDelete: () => _handleDelete(context, task),
                  )
                      .animate()
                      .fadeIn(duration: 200.ms, delay: (index * 25).ms)
                      .slideY(begin: 0.08, duration: 200.ms);
                },
                childCount: visibleTasks.length,
              ),
            ),
          ),
      ],
    );
  }
}

class _TabButton extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final int? badgeCount;
  final bool isAlert;

  const _TabButton({
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.badgeCount,
    this.isAlert = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final isAlertActive = isAlert && badgeCount != null && badgeCount! > 0;

    return GestureDetector(
      onTap: () {
        HapticHelper.light();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected
              ? colorScheme.primary
              : (isAlertActive
                  ? (isDark ? AppColors.overdue.withValues(alpha: 0.18) : AppColors.overdueBg)
                  : colorScheme.surfaceContainerHighest),
          borderRadius: AppDimensions.roundedFull,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: AppTypography.labelMedium.copyWith(
                color: isSelected
                    ? colorScheme.onPrimary
                    : (isAlertActive
                        ? AppColors.overdue
                        : colorScheme.onSurfaceVariant),
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
            if (badgeCount != null && badgeCount! > 0) ...[
              const SizedBox(width: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: isSelected ? colorScheme.onPrimary : AppColors.overdue,
                  borderRadius: AppDimensions.roundedFull,
                ),
                child: Text(
                  '$badgeCount',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: isSelected ? AppColors.overdue : Colors.white,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
