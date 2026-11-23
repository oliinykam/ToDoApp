import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/haptic_helper.dart';
import '../../blocs/auth/auth_cubit.dart';
import '../../blocs/task/task_cubit.dart';
import '../../blocs/theme/theme_cubit.dart';
import '../../widgets/analytics/activity_heatmap.dart';
import '../../widgets/auth/auth_modal_sheet.dart';
import '../../widgets/common/custom_button.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _isManualSyncing = false;

  String _getInitials(String? fullName, String? email) {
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

  IconData _themeIcon(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return Icons.wb_sunny_outlined;
      case ThemeMode.dark:
        return Icons.dark_mode_outlined;
      case ThemeMode.system:
        return Icons.brightness_auto_outlined;
    }
  }

  String _themeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'Світла (Material 3)';
      case ThemeMode.dark:
        return 'Темна (Material 3)';
      case ThemeMode.system:
        return 'Системна (Material 3)';
    }
  }

  Future<void> _showThemePicker(BuildContext context, ThemeMode currentMode) {
    final themeCubit = context.read<ThemeCubit>();
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final colorScheme = Theme.of(sheetContext).colorScheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppDimensions.lg,
              0,
              AppDimensions.lg,
              AppDimensions.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Тема застосунку', style: AppTypography.titleLarge),
                const SizedBox(height: AppDimensions.md),
                for (final option in [
                  (ThemeMode.light, Icons.wb_sunny_outlined, 'Світла (Material 3)'),
                  (ThemeMode.dark, Icons.dark_mode_outlined, 'Темна (Material 3)'),
                  (ThemeMode.system, Icons.brightness_auto_outlined, 'Системна (Material 3)'),
                ])
                  ListTile(
                    leading: Icon(
                      option.$2,
                      color: currentMode == option.$1
                          ? colorScheme.primary
                          : colorScheme.onSurfaceVariant,
                    ),
                    title: Text(option.$3, style: AppTypography.bodyLarge),
                    trailing: currentMode == option.$1
                        ? Icon(Icons.check, color: colorScheme.primary)
                        : null,
                    shape: RoundedRectangleBorder(
                      borderRadius: AppDimensions.roundedMd,
                    ),
                    onTap: () {
                      HapticHelper.light();
                      themeCubit.setThemeMode(option.$1);
                      Navigator.of(sheetContext).pop();
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _triggerManualSync(BuildContext context) async {
    if (_isManualSyncing) return;
    HapticHelper.light();
    final taskCubit = context.read<TaskCubit>();
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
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
      messenger.showSnackBar(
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

  @override
  Widget build(BuildContext context) {
    final authState = context.watch<AuthCubit>().state;
    final taskState = context.watch<TaskCubit>().state;
    final themeMode = context.watch<ThemeCubit>().state;
    final user = authState.user;

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final pendingCount =
        taskState.tasks.where((t) => t.syncStatus == 'pending').length;

    final badgeColor = !authState.isAuthenticated
        ? AppColors.priorityMedium
        : AppColors.completed;
    final badgeBg = isDark
        ? badgeColor.withValues(alpha: 0.18)
        : (!authState.isAuthenticated
            ? AppColors.priorityMediumBg
            : AppColors.completedBg);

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
                      backgroundColor: authState.isAuthenticated
                          ? colorScheme.primaryContainer
                          : colorScheme.surfaceContainerHighest,
                      child: authState.isAuthenticated
                          ? Text(
                              _getInitials(user?.fullName, user?.email),
                              style: AppTypography.displayLarge.copyWith(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: colorScheme.primary,
                              ),
                            )
                          : Icon(
                              Icons.person_outline_rounded,
                              size: 32,
                              color: colorScheme.onSurfaceVariant,
                            ),
                    ),
                    const SizedBox(width: AppDimensions.lg),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            authState.isAuthenticated
                                ? (user?.fullName ?? (user?.email?.split('@').first ?? 'Користувач'))
                                : 'Гість (Офлайн)',
                            style: AppTypography.titleLarge.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            authState.isAuthenticated
                                ? (user?.email ?? 'Хмарний сеанс')
                                : 'Дані зберігаються локально на цьому пристрої',
                            style: AppTypography.bodySmall.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: badgeBg,
                              borderRadius: AppDimensions.roundedFull,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  !authState.isAuthenticated
                                      ? Icons.cloud_off_rounded
                                      : Icons.cloud_done_rounded,
                                  size: 13,
                                  color: badgeColor,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  !authState.isAuthenticated ? 'Офлайн' : 'Хмара',
                                  style: AppTypography.labelSmall.copyWith(
                                    color: badgeColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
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

            // Activity Heatmap & Streak Section (GitHub style)
            Text('Особиста продуктивність', style: AppTypography.titleLarge),
            const SizedBox(height: AppDimensions.md),

            ActivityHeatmap(tasks: taskState.tasks),
            const SizedBox(height: AppDimensions.xl),

            // App Settings Section
            Text('Налаштування', style: AppTypography.titleLarge),
            const SizedBox(height: AppDimensions.md),

            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(_themeIcon(themeMode)),
                    title: const Text('Тема застосунку'),
                    subtitle: Text(_themeLabel(themeMode)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      HapticHelper.light();
                      _showThemePicker(context, themeMode);
                    },
                  ),
                  const Divider(height: 1),
                  if (!authState.isAuthenticated)
                    ListTile(
                      leading: const Icon(Icons.cloud_off_outlined),
                      title: const Text('Локальний режим (Офлайн)'),
                      subtitle: const Text('Дані зберігаються лише на цьому пристрої'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        HapticHelper.light();
                        AuthModalSheet.show(context);
                      },
                    )
                  else if (pendingCount > 0)
                    ListTile(
                      leading: const Icon(Icons.cloud_sync_outlined),
                      title: const Text('Хмарна синхронізація'),
                      subtitle: Text('Очікує відправки в хмару ($pendingCount змін)'),
                      trailing: _isManualSyncing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.sync, color: AppColors.syncPending),
                      onTap: () => _triggerManualSync(context),
                    )
                  else
                    ListTile(
                      leading: const Icon(Icons.cloud_done_outlined),
                      title: const Text('Хмарна синхронізація'),
                      subtitle: const Text('Синхронізовано з Cloud Firestore (Offline-First)'),
                      trailing: _isManualSyncing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.check, color: AppColors.completed),
                      onTap: () => _triggerManualSync(context),
                    ),
                  const Divider(height: 1),
                  ListTile(
                    leading: SizedBox(
                      width: 24,
                      height: 24,
                      child: OverflowBox(
                        maxWidth: 44,
                        maxHeight: 44,
                        child: Image.asset(
                          isDark ? 'assets/images/Icon_dark.png' : 'assets/images/Icon_white.png',
                          key: const ValueKey('about_app_icon'),
                          width: 44,
                          height: 44,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                    title: const Text('Про застосунок'),
                    subtitle: const Text('To-Do App, v1.0.0'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppDimensions.xxl),

            // Logout / Switch button
            if (!authState.isAuthenticated)
              CustomButton(
                label: 'Увійти для хмарної синхронізації',
                icon: Icons.login,
                onPressed: () {
                  HapticHelper.medium();
                  AuthModalSheet.show(context);
                },
              )
            else
              CustomButton(
                label: 'Вийти з акаунта',
                variant: ButtonVariant.outlined,
                icon: Icons.logout,
                onPressed: () {
                  HapticHelper.medium();
                  context.read<AuthCubit>().signOut();
                  context.read<TaskCubit>().switchUser('guest-1', clearPreviousData: false);
                  ScaffoldMessenger.of(context).clearSnackBars();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Ви вийшли з облікового запису. Додаток перейшов в офлайн-режим.'),
                      duration: Duration(seconds: 3),
                    ),
                  );
                },
              ),
            const SizedBox(height: AppDimensions.xl),
          ],
        ),
      ),
    );
  }
}
