import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/utils/haptic_helper.dart';
import '../../../domain/models/task_model.dart';

class ActivityHeatmap extends StatefulWidget {
  final List<TaskModel> tasks;

  const ActivityHeatmap({super.key, required this.tasks});

  @override
  State<ActivityHeatmap> createState() => _ActivityHeatmapState();
}

class _ActivityHeatmapState extends State<ActivityHeatmap> {
  final ScrollController _scrollController = ScrollController();
  static const int _numWeeks = 14;

  @override
  void initState() {
    super.initState();
    // Auto-scroll to the right so current days are visible immediately
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  String _dateKey(DateTime dt) {
    final y = dt.year;
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Map<String, int> _buildCompletionsMap() {
    final map = <String, int>{};

    for (final task in widget.tasks) {
      if (task.isCompleted && task.completedAt != null) {
        final key = _dateKey(task.completedAt!);
        map[key] = (map[key] ?? 0) + 1;
      }
    }

    return map;
  }

  /// Calculates current streak and longest streak in days
  (int currentStreak, int longestStreak) _calculateStreaks(Map<String, int> map) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    // Current streak
    int current = 0;
    DateTime checkDate = today;

    // If no tasks completed today yet, check if streak is alive from yesterday
    if ((map[_dateKey(today)] ?? 0) == 0) {
      checkDate = today.subtract(const Duration(days: 1));
    }

    while ((map[_dateKey(checkDate)] ?? 0) > 0) {
      current++;
      checkDate = checkDate.subtract(const Duration(days: 1));
    }

    // Longest streak
    int longest = 0;
    int temp = 0;
    final startDate = today.subtract(const Duration(days: 120));

    for (int i = 0; i <= 120; i++) {
      final d = startDate.add(Duration(days: i));
      if ((map[_dateKey(d)] ?? 0) > 0) {
        temp++;
        if (temp > longest) longest = temp;
      } else {
        temp = 0;
      }
    }

    if (current > longest) longest = current;

    return (current, longest);
  }

  Color _getColorForCount(int count, bool isFuture) {
    if (isFuture) return Colors.transparent;
    if (count == 0) return AppColors.surfaceVariant;
    if (count == 1) return const Color(0xFFA7F3D0); // Light green
    if (count == 2) return const Color(0xFF34D399); // Medium green
    if (count == 3) return const Color(0xFF10B981); // Emerald green
    return const Color(0xFF047857); // Deep dark green
  }

  @override
  Widget build(BuildContext context) {
    final completionsMap = _buildCompletionsMap();
    final (currentStreak, longestStreak) = _calculateStreaks(completionsMap);

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    // End date is Sunday of current week
    final daysToSunday = 7 - today.weekday;
    final endDate = today.add(Duration(days: daysToSunday));
    final startDate = endDate.subtract(const Duration(days: _numWeeks * 7 - 1));

    final totalCompleted = widget.tasks.where((t) => t.isCompleted).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Streak Banner
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppDimensions.lg),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFFFF7ED), Color(0xFFFEF3C7)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: AppDimensions.roundedLg,
            border: Border.all(color: const Color(0xFFFDBA74), width: 1.2),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFEA580C).withValues(alpha: 0.08),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: const BoxDecoration(
                  color: Color(0xFFFFEDD5),
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: Text('🔥', style: TextStyle(fontSize: 28)),
                ),
              ),
              const SizedBox(width: AppDimensions.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '$currentStreak ${currentStreak == 1 ? 'день' : (currentStreak >= 2 && currentStreak <= 4 ? 'дні' : 'днів')}',
                          style: AppTypography.displayLarge.copyWith(
                            fontSize: 22,
                            color: const Color(0xFFC2410C),
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEA580C),
                            borderRadius: AppDimensions.roundedFull,
                          ),
                          child: const Text(
                            'СТРІК',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      currentStreak > 0
                          ? 'Ти щодня закриваєш завдання! Не зупиняйся.'
                          : 'Закрий сьогодні задачу, щоб розпочати новий стрік!',
                      style: AppTypography.bodySmall.copyWith(
                        color: const Color(0xFF9A3412),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('Рекорд', style: AppTypography.bodySmall.copyWith(fontSize: 10)),
                  Text(
                    '🏆 $longestStreak дн.',
                    style: AppTypography.labelLarge.copyWith(
                      color: const Color(0xFF9A3412),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppDimensions.lg),

        // 2. GitHub-style Activity Heatmap Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppDimensions.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Активність (Heatmap)', style: AppTypography.titleMedium),
                    Text(
                      'Всього: $totalCompleted завдань',
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Як на GitHub: темніший колір — більше виконаних справ',
                  style: AppTypography.bodySmall,
                ),
                const SizedBox(height: AppDimensions.md),

                // Heatmap Calendar Grid with Weekday Labels
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Weekday labels (Пн, Ср, Пт)
                    Padding(
                      padding: const EdgeInsets.only(top: 2, right: 6),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const SizedBox(height: 2),
                          _WeekdayLabel('Пн'),
                          const SizedBox(height: 14),
                          _WeekdayLabel('Ср'),
                          const SizedBox(height: 14),
                          _WeekdayLabel('Пт'),
                          const SizedBox(height: 14),
                          _WeekdayLabel('Нд'),
                        ],
                      ),
                    ),

                    // Scrollable Grid
                    Expanded(
                      child: SingleChildScrollView(
                        controller: _scrollController,
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (int w = 0; w < _numWeeks; w++)
                              Padding(
                                padding: const EdgeInsets.only(right: 4),
                                child: Column(
                                  children: [
                                    for (int d = 0; d < 7; d++) ...[
                                      () {
                                        final dayDate = startDate.add(Duration(days: w * 7 + d));
                                        final isFuture = dayDate.isAfter(today);
                                        final count = isFuture ? 0 : (completionsMap[_dateKey(dayDate)] ?? 0);
                                        final color = _getColorForCount(count, isFuture);

                                        return Tooltip(
                                          message: isFuture
                                              ? 'Майбутня дата'
                                              : '${DateFormatter.formatShortDate(dayDate)}: $count ${count == 1 ? 'завдання' : 'завдань'} виконано',
                                          child: GestureDetector(
                                            onTap: () {
                                              if (isFuture) return;
                                              HapticHelper.light();
                                              ScaffoldMessenger.of(context).clearSnackBars();
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                SnackBar(
                                                  duration: const Duration(seconds: 2),
                                                  content: Text(
                                                    '${DateFormatter.formatShortDate(dayDate)}: $count виконано',
                                                  ),
                                                ),
                                              );
                                            },
                                            child: Container(
                                              width: 14,
                                              height: 14,
                                              margin: const EdgeInsets.symmetric(vertical: 2),
                                              decoration: BoxDecoration(
                                                color: color,
                                                borderRadius: BorderRadius.circular(3),
                                                border: Border.all(
                                                  color: isFuture
                                                      ? Colors.transparent
                                                      : (count > 0
                                                          ? color.withValues(alpha: 0.8)
                                                          : AppColors.outline),
                                                  width: 0.6,
                                                ),
                                              ),
                                            ),
                                          ),
                                        );
                                      }(),
                                    ],
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppDimensions.md),

                // Heatmap Legend
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text('Менше', style: AppTypography.bodySmall.copyWith(fontSize: 10)),
                    const SizedBox(width: 4),
                    _LegendBox(const Color(0xFFF1F5F9), hasBorder: true),
                    _LegendBox(const Color(0xFFA7F3D0)),
                    _LegendBox(const Color(0xFF34D399)),
                    _LegendBox(const Color(0xFF10B981)),
                    _LegendBox(const Color(0xFF047857)),
                    const SizedBox(width: 4),
                    Text('Більше', style: AppTypography.bodySmall.copyWith(fontSize: 10)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _WeekdayLabel extends StatelessWidget {
  final String text;
  const _WeekdayLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 14,
      child: Text(
        text,
        style: AppTypography.bodySmall.copyWith(fontSize: 9, color: AppColors.textMuted),
      ),
    );
  }
}

class _LegendBox extends StatelessWidget {
  final Color color;
  final bool hasBorder;

  const _LegendBox(this.color, {this.hasBorder = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 11,
      height: 11,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(2.5),
        border: hasBorder ? Border.all(color: AppColors.outline, width: 0.6) : null,
      ),
    );
  }
}
