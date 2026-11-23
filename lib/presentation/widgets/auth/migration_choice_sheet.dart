import 'package:flutter/material.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/haptic_helper.dart';

/// Modal bottom sheet allowing users to choose whether to merge their local
/// guest tasks with their account or discard them and load from the cloud.
class MigrationChoiceSheet extends StatelessWidget {
  final int tasksCount;
  final VoidCallback onMerge;
  final VoidCallback onDiscard;

  const MigrationChoiceSheet({
    super.key,
    required this.tasksCount,
    required this.onMerge,
    required this.onDiscard,
  });

  static Future<void> show(
    BuildContext context, {
    required int tasksCount,
    required VoidCallback onMerge,
    required VoidCallback onDiscard,
  }) {
    return showModalBottomSheet(
      context: context,
      isDismissible: false,
      enableDrag: false,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => MigrationChoiceSheet(
        tasksCount: tasksCount,
        onMerge: onMerge,
        onDiscard: onDiscard,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppDimensions.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.cloud_sync_rounded,
                    color: colorScheme.primary,
                    size: 26,
                  ),
                ),
                const SizedBox(width: AppDimensions.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Зберегти поточні завдання?',
                        style: AppTypography.titleLarge,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Знайдено $tasksCount локальних завдань',
                        style: AppTypography.bodySmall.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppDimensions.lg),
            Text(
              'Ви створили завдання в гостьовому режимі. Як ви бажаєте вчинити з ними при вході в акаунт?',
              style: AppTypography.bodyMedium.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppDimensions.lg),

            // Option 1: Merge with account (Recommended)
            Card(
              elevation: 0,
              color: colorScheme.primaryContainer.withValues(alpha: 0.35),
              shape: RoundedRectangleBorder(
                borderRadius: AppDimensions.roundedMd,
                side: BorderSide(
                  color: colorScheme.primary.withValues(alpha: 0.5),
                  width: 1.5,
                ),
              ),
              child: ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: colorScheme.primary,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.merge_type_rounded,
                    color: colorScheme.onPrimary,
                    size: 20,
                  ),
                ),
                title: Text(
                  'Обʼєднати з акаунтом (Рекомендовано)',
                  style: AppTypography.titleMedium.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  'Додати локальні завдання до вашого хмарного акаунта',
                  style: AppTypography.bodySmall.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                onTap: () {
                  HapticHelper.medium();
                  Navigator.of(context).pop();
                  onMerge();
                },
              ),
            ),
            const SizedBox(height: AppDimensions.md),

            // Option 2: Discard and load only cloud
            Card(
              elevation: 0,
              color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
              shape: RoundedRectangleBorder(
                borderRadius: AppDimensions.roundedMd,
                side: BorderSide(
                  color: colorScheme.outline,
                  width: 1,
                ),
              ),
              child: ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.cloud_download_outlined,
                    color: colorScheme.onSurfaceVariant,
                    size: 20,
                  ),
                ),
                title: Text(
                  'Завантажити тільки з хмари',
                  style: AppTypography.titleMedium,
                ),
                subtitle: Text(
                  'Очистити гостьові записи та використовувати тільки дані акаунта',
                  style: AppTypography.bodySmall.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                onTap: () {
                  HapticHelper.medium();
                  Navigator.of(context).pop();
                  onDiscard();
                },
              ),
            ),
            const SizedBox(height: AppDimensions.xl),
          ],
        ),
      ),
    );
  }
}

