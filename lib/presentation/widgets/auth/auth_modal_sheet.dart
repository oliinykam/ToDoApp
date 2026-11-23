import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/haptic_helper.dart';
import '../../blocs/auth/auth_cubit.dart';
import '../../blocs/task/task_cubit.dart';
import '../common/custom_button.dart';
import '../common/custom_text_field.dart';
import 'migration_choice_sheet.dart';

class AuthModalSheet extends StatefulWidget {
  const AuthModalSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const AuthModalSheet(),
    );
  }

  @override
  State<AuthModalSheet> createState() => _AuthModalSheetState();
}

class _AuthModalSheetState extends State<AuthModalSheet> {
  final _formKey = GlobalKey<FormState>();
  bool _isSignUp = false;
  bool _obscurePassword = true;

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    final name = _nameController.text.trim();

    HapticHelper.medium();

    if (_isSignUp) {
      context.read<AuthCubit>().registerWithEmail(
            email: email,
            password: password,
            fullName: name.isNotEmpty ? name : null,
          );
    } else {
      context.read<AuthCubit>().loginWithEmail(email, password);
    }
  }

  void _googleSignIn() {
    HapticHelper.medium();
    context.read<AuthCubit>().signInWithGoogle();
  }

  void _continueAsGuest() {
    HapticHelper.light();
    context.read<TaskCubit>().switchUser('guest-1', clearPreviousData: true);
    context.read<AuthCubit>().continueAsGuest();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return BlocConsumer<AuthCubit, AuthState>(
      listenWhen: (prev, curr) => prev.status != curr.status && curr.isAuthenticated,
      listener: (context, state) async {
        if (state.isAuthenticated && !state.isGuest) {
          final newUserId = state.user?.id;
          final taskCubit = context.read<TaskCubit>();
          final currentTasks = taskCubit.state.tasks;
          final hasTasks = currentTasks.isNotEmpty;

          if (hasTasks) {
            if (_isSignUp) {
              // Option 3: Registration automatically migrates local guest tasks
              await taskCubit.switchUser(newUserId, migratePreviousData: true);
              if (context.mounted) {
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('✓ Реєстрація успішна! Ваші завдання збережено в акаунті'),
                    backgroundColor: AppColors.completed,
                    duration: Duration(seconds: 4),
                  ),
                );
              }
              return;
            } else {
              // Option 3: Sign in to existing account prompts MigrationChoiceSheet
              Navigator.of(context).pop();
              if (context.mounted) {
                await MigrationChoiceSheet.show(
                  context,
                  tasksCount: currentTasks.length,
                  onMerge: () async {
                    await taskCubit.switchUser(newUserId, migratePreviousData: true);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('✓ Локальні завдання обʼєднано з вашим акаунтом'),
                          backgroundColor: AppColors.completed,
                          duration: Duration(seconds: 4),
                        ),
                      );
                    }
                  },
                  onDiscard: () async {
                    await taskCubit.switchUser(newUserId, clearPreviousData: true);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Завантажено дані вашого акаунта'),
                          duration: Duration(seconds: 3),
                        ),
                      );
                    }
                  },
                );
              }
              return;
            }
          }

          // If no guest tasks exist, standard seamless switch
          await taskCubit.switchUser(newUserId, clearPreviousData: false);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Вхід виконано: ${state.user?.email ?? state.user?.fullName}'),
                backgroundColor: AppColors.priorityLow,
                duration: const Duration(seconds: 3),
              ),
            );
            Navigator.of(context).pop();
          }
        }
      },
      builder: (context, state) {
        final colorScheme = Theme.of(context).colorScheme;
        return Container(
          decoration: BoxDecoration(
            color: colorScheme.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(AppDimensions.radiusXl)),
          ),
          padding: EdgeInsets.only(
            left: AppDimensions.lg,
            right: AppDimensions.lg,
            top: AppDimensions.md,
            bottom: AppDimensions.lg + bottomInset,
          ),
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Drag handle
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: colorScheme.outline,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppDimensions.md),

                  // Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _isSignUp ? 'Створення акаунту' : 'Вхід в акаунт',
                        style: AppTypography.headlineMedium,
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  Text(
                    _isSignUp
                        ? 'Зареєструйтесь для збереження завдань у хмарі'
                        : 'Увійдіть для синхронізації з хмарою Firestore',
                    style: AppTypography.bodySmall.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppDimensions.md),

                  // Segmented Tabs: Вхід / Реєстрація
                  Container(
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
                    ),
                    padding: const EdgeInsets.all(4),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              HapticHelper.selection();
                              setState(() => _isSignUp = false);
                              context.read<AuthCubit>().clearError();
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: !_isSignUp ? colorScheme.surface : Colors.transparent,
                                borderRadius: BorderRadius.circular(AppDimensions.radiusSm),
                                boxShadow: !_isSignUp
                                    ? [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: 0.06),
                                          blurRadius: 4,
                                          offset: const Offset(0, 2),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Text(
                                'Вхід',
                                textAlign: TextAlign.center,
                                style: AppTypography.labelLarge.copyWith(
                                  color: !_isSignUp
                                      ? colorScheme.primary
                                      : colorScheme.onSurfaceVariant,
                                  fontWeight: !_isSignUp ? FontWeight.bold : FontWeight.normal,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              HapticHelper.selection();
                              setState(() => _isSignUp = true);
                              context.read<AuthCubit>().clearError();
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: _isSignUp ? colorScheme.surface : Colors.transparent,
                                borderRadius: BorderRadius.circular(AppDimensions.radiusSm),
                                boxShadow: _isSignUp
                                    ? [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: 0.06),
                                          blurRadius: 4,
                                          offset: const Offset(0, 2),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Text(
                                'Реєстрація',
                                textAlign: TextAlign.center,
                                style: AppTypography.labelLarge.copyWith(
                                  color: _isSignUp
                                      ? colorScheme.primary
                                      : colorScheme.onSurfaceVariant,
                                  fontWeight: _isSignUp ? FontWeight.bold : FontWeight.normal,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppDimensions.lg),

                  // Error Banner
                  if (state.errorMessage != null && state.errorMessage!.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.all(AppDimensions.sm),
                      decoration: BoxDecoration(
                        color: AppColors.priorityCritical.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(AppDimensions.radiusSm),
                        border: Border.all(color: AppColors.priorityCritical.withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline, color: AppColors.priorityCritical, size: 20),
                          const SizedBox(width: AppDimensions.sm),
                          Expanded(
                            child: Text(
                              state.errorMessage!,
                              style: AppTypography.bodySmall.copyWith(color: AppColors.priorityCritical),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppDimensions.md),
                  ],

                  // Full Name (Only for Registration)
                  if (_isSignUp) ...[
                    CustomTextField(
                      controller: _nameController,
                      labelText: "Повне ім'я",
                      hintText: "Олександр Коваленко",
                      prefixIcon: Icons.person_outline,
                      textInputAction: TextInputAction.next,
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return "Введіть ваше ім'я";
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: AppDimensions.md),
                  ],

                  // Email
                  CustomTextField(
                    controller: _emailController,
                    labelText: 'Електронна пошта',
                    hintText: 'example@gmail.com',
                    prefixIcon: Icons.email_outlined,
                    textInputAction: TextInputAction.next,
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return 'Введіть email';
                      }
                      if (!val.contains('@') || !val.contains('.')) {
                        return 'Введіть коректну електронну адресу';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppDimensions.md),

                  // Password
                  CustomTextField(
                    controller: _passwordController,
                    labelText: 'Пароль',
                    hintText: 'Мінімум 6 символів',
                    prefixIcon: Icons.lock_outline,
                    obscureText: _obscurePassword,
                    textInputAction: TextInputAction.done,
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                        size: 20,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                    ),
                    validator: (val) {
                      if (val == null || val.length < 6) {
                        return 'Пароль має містити щонайменше 6 символів';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppDimensions.lg),

                  // Primary Submit Button
                  CustomButton(
                    label: _isSignUp ? 'Створити акаунт' : 'Увійти',
                    icon: _isSignUp ? Icons.person_add : Icons.login,
                    isLoading: state.isLoading,
                    onPressed: state.isLoading ? null : _submit,
                  ),
                  const SizedBox(height: AppDimensions.md),

                  // Divider
                  Row(
                    children: [
                      const Expanded(child: Divider()),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: AppDimensions.md),
                        child: Text(
                          'або',
                          style: AppTypography.bodySmall.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const Expanded(child: Divider()),
                    ],
                  ),
                  const SizedBox(height: AppDimensions.md),

                  // Google Sign-In Button
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(AppDimensions.buttonHeight),
                      side: BorderSide(color: colorScheme.outline),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
                      ),
                      backgroundColor: colorScheme.surface,
                    ),
                    icon: const Icon(Icons.g_mobiledata_rounded, size: 28, color: Colors.red),
                    label: Text(
                      'Увійти через Google',
                      style: AppTypography.labelLarge.copyWith(color: colorScheme.onSurface),
                    ),
                    onPressed: state.isLoading ? null : _googleSignIn,
                  ),
                  const SizedBox(height: AppDimensions.sm),

                  // Guest button
                  TextButton.icon(
                    icon: const Icon(Icons.person_off_outlined, size: 18),
                    label: const Text('Продовжити як гість (офлайн)'),
                    onPressed: state.isLoading ? null : _continueAsGuest,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
