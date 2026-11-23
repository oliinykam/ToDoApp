import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_formatter.dart';

class DeadlineBadge extends StatelessWidget {
  final DateTime? dueDate;
  final bool isCompleted;

  const DeadlineBadge({
    super.key,
    required this.dueDate,
    this.isCompleted = false,
  });

  @override
  Widget build(BuildContext context) {
    if (dueDate == null) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final isOverdue = DateFormatter.isOverdue(dueDate, isCompleted);
    final text = DateFormatter.formatDeadline(dueDate);

    final fgColor = isCompleted
        ? colorScheme.onSurfaceVariant
        : (isOverdue ? AppColors.overdue : colorScheme.onSurfaceVariant);
    final bgColor = isOverdue && !isCompleted
        ? (isDark ? AppColors.overdue.withValues(alpha: 0.18) : AppColors.overdueBg)
        : colorScheme.surfaceContainerHighest;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: AppDimensions.roundedFull,
        border: isOverdue && !isCompleted
            ? Border.all(color: AppColors.overdue.withValues(alpha: 0.3))
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isOverdue && !isCompleted ? Icons.alarm : Icons.calendar_today_outlined,
            size: 12,
            color: fgColor,
          ),
          const SizedBox(width: 4),
          Text(
            text,
            style: AppTypography.labelSmall.copyWith(
              color: fgColor,
              fontWeight: isOverdue && !isCompleted ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
