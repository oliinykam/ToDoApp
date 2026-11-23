import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_typography.dart';

class SyncStatusBadge extends StatelessWidget {
  final String status; // 'synced', 'pending', 'offline'

  const SyncStatusBadge({
    super.key,
    this.status = 'synced',
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    Color dotColor;
    String label;

    switch (status) {
      case 'syncing':
        dotColor = AppColors.syncPending;
        label = 'Синхронізація...';
        break;
      case 'local':
        dotColor = colorScheme.primary;
        label = 'Локально';
        break;
      case 'pending':
        dotColor = AppColors.syncPending;
        label = 'Очікує синхр.';
        break;
      case 'offline':
        dotColor = AppColors.syncOffline;
        label = 'Офлайн';
        break;
      case 'synced':
      default:
        dotColor = AppColors.syncSynced;
        label = 'Хмара OK';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: AppDimensions.roundedFull,
        border: Border.all(color: colorScheme.outline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: AppTypography.labelSmall.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }
}
