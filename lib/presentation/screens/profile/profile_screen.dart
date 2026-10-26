import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/haptic_helper.dart';
import '../../blocs/auth/auth_cubit.dart';
import '../../blocs/task/task_cubit.dart';
import '../../widgets/common/custom_button.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authState = context.watch<AuthCubit>().state;
    final taskState = context.watch<TaskCubit>().state;
    final user = authState.user;

    final completionPercentage = (taskState.completionRate * 100).toInt();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Профіль та аналітика'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppDimensions.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // User Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppDimensions.lg),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 30,
                      backgroundColor: AppColors.primaryContainer,
                      child: Text(
                        (user?.fullName.isNotEmpty == true
                            ? user!.fullName.substring(0, 1).toUpperCase()
                            : 'U'),
                        style: AppTypography.displayLarge.copyWith(
                          fontSize: 24,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppDimensions.lg),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.fullName ?? 'Користувач',
                            style: AppTypography.titleLarge,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            user?.email ?? 'Гостьовий сеанс (Local-First)',
                            style: AppTypography.bodySmall,
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: authState.isGuest
                                  ? AppColors.priorityMediumBg
                                  : AppColors.completedBg,
                              borderRadius: AppDimensions.roundedFull,
                            ),
                            child: Text(
                              authState.isGuest ? 'Офлайн гість' : 'Авторизований',
                              style: AppTypography.labelSmall.copyWith(
                                color: authState.isGuest
                                    ? AppColors.priorityMedium
                                    : AppColors.completed,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppDimensions.xl),

            // Productivity Analytics Section
            Text('Особиста продуктивність', style: AppTypography.titleLarge),
            const SizedBox(height: AppDimensions.md),

            // Stat Cards Grid
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    title: 'Всього задач',
                    value: '${taskState.totalCount}',
                    icon: Icons.assignment_outlined,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: AppDimensions.md),
                Expanded(
                  child: _StatCard(
                    title: 'Виконано',
                    value: '${taskState.completedCount}',
                    icon: Icons.check_circle_outline,
                    color: AppColors.completed,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppDimensions.md),
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    title: 'Успішність',
                    value: '$completionPercentage%',
                    icon: Icons.trending_up_rounded,
                    color: AppColors.secondary,
                  ),
                ),
                const SizedBox(width: AppDimensions.md),
                Expanded(
                  child: _StatCard(
                    title: 'Протерміновано',
                    value: '${taskState.overdueCount}',
                    icon: Icons.warning_amber_rounded,
                    color: AppColors.overdue,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppDimensions.xl),

            // App Settings Section
            Text('Налаштування', style: AppTypography.titleLarge),
            const SizedBox(height: AppDimensions.md),

            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.wb_sunny_outlined),
                    title: const Text('Тема застосунку'),
                    subtitle: const Text('Світла (Material 3)'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      HapticHelper.light();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Активна світла тема Material 3')),
                      );
                    },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.cloud_sync_outlined),
                    title: const Text('Синхронізація (Offline-First)'),
                    subtitle: const Text('Локальна база як джерело істини'),
                    trailing: const Icon(Icons.check, color: AppColors.completed),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.info_outline),
                    title: const Text('Про застосунок'),
                    subtitle: const Text('To-Do App (Варіант №25), v1.0.0'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppDimensions.xxl),

            // Logout / Switch button
            if (authState.isGuest)
              CustomButton(
                label: 'Увійти для хмарної синхронізації',
                icon: Icons.login,
                onPressed: () {
                  HapticHelper.medium();
                  context.read<AuthCubit>().loginWithEmail('andrii.oliinyk.23@pnu.edu.ua', '123456');
                },
              )
            else
              CustomButton(
                label: 'Перейти в гостьовий режим',
                variant: ButtonVariant.outlined,
                icon: Icons.logout,
                onPressed: () {
                  HapticHelper.medium();
                  context.read<AuthCubit>().continueAsGuest();
                },
              ),
            const SizedBox(height: AppDimensions.xl),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(title, style: AppTypography.bodySmall),
                Icon(icon, size: 20, color: color),
              ],
            ),
            const SizedBox(height: AppDimensions.sm),
            Text(
              value,
              style: AppTypography.displayLarge.copyWith(fontSize: 26, color: color),
            ),
          ],
        ),
      ),
    );
  }
}
