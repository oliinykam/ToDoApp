import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/haptic_helper.dart';

class TaskCheckbox extends StatelessWidget {
  final bool isCompleted;
  final ValueChanged<bool> onChanged;

  const TaskCheckbox({
    super.key,
    required this.isCompleted,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticHelper.medium();
        onChanged(!isCompleted);
      },
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeInOut,
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          color: isCompleted ? AppColors.completed : Colors.transparent,
          shape: BoxShape.circle,
          border: Border.all(
            color: isCompleted
                ? AppColors.completed
                : Theme.of(context).colorScheme.outlineVariant,
            width: 2,
          ),
        ),
        child: isCompleted
            ? const Icon(
                Icons.check,
                size: 16,
                color: Colors.white,
              )
            : null,
      ),
    );
  }
}
