import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_typography.dart';

class SubtaskProgressBar extends StatelessWidget {
  final int total;
  final int completed;

  const SubtaskProgressBar({
    super.key,
    required this.total,
    required this.completed,
  });

  @override
  Widget build(BuildContext context) {
    if (total == 0) return const SizedBox.shrink();

    final colorScheme = Theme.of(context).colorScheme;
    final ratio = completed / total;
    final isAllDone = completed == total;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          isAllDone ? Icons.check_circle : Icons.checklist_rounded,
          size: 14,
          color: isAllDone ? AppColors.completed : colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 4),
        Text(
          '$completed/$total',
          style: AppTypography.labelSmall.copyWith(
            color: isAllDone ? AppColors.completed : colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 6),
        SizedBox(
          width: 36,
          height: 4,
          child: ClipRRect(
            borderRadius: AppDimensions.roundedFull,
            child: LinearProgressIndicator(
              value: ratio,
              backgroundColor: colorScheme.outline,
              valueColor: AlwaysStoppedAnimation<Color>(
                isAllDone ? AppColors.completed : colorScheme.primary,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
