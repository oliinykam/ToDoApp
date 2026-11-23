import 'package:flutter/material.dart';
import '../../../core/theme/app_dimensions.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/utils/haptic_helper.dart';
import '../../../domain/models/task_model.dart';

class ActivityHeatmap extends StatefulWidget {
  final List<TaskModel> tasks;

  static const List<String> zeroSeriesMessages = [
    'Виконай завдання, щоб розпочати серію!',
    'Кожна велика справа починається з маленького кроку. Почни сьогодні!',
    'Виконай завдання та розпочни серію!',
  ];

  static const List<String> activeSeriesMessages = [
    'Ти вже увійшов у ритм. Не зупиняйся!',
    'Кожен день наближає тебе до мети. Так тримати!',
    'Твоя серія триває! Продовжуй у тому ж дусі!',
  ];

  const ActivityHeatmap({super.key, required this.tasks});

  @override
  State<ActivityHeatmap> createState() => _ActivityHeatmapState();
}

class _ActivityHeatmapState extends State<ActivityHeatmap> {
  final ScrollController _scrollController = ScrollController();
  static const int _numWeeks = 14;
  static const double _cellSize = 14.0;
  static const double _cellVerticalMargin = 2.0;
  static const List<String> _weekdayLabels = ['Пн', '', 'Ср', '', 'Пт', '', 'Нд'];
  static const List<Color> _lightPalette = [
    Color(0xFFA7F3D0),
    Color(0xFF34D399),
    Color(0xFF10B981),
    Color(0xFF047857),
  ];
  static const List<Color> _darkPalette = [
    Color(0xFF064E3B),
    Color(0xFF047857),
    Color(0xFF10B981),
    Color(0xFF34D399),
  ];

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
        final key = _dateKey(task.completedAt!.toLocal());
        map[key] = (map[key] ?? 0) + 1;
      }
    }

    return map;
  }

  String _dayWord(int count) {
    final mod100 = count % 100;
    final mod10 = count % 10;
    if (mod100 >= 11 && mod100 <= 14) {
      return 'днів';
    }
    if (mod10 == 1) {
      return 'день';
    }
    if (mod10 >= 2 && mod10 <= 4) {
      return 'дні';
    }
    return 'днів';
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
      checkDate = DateTime(today.year, today.month, today.day - 1);
    }

    while ((map[_dateKey(checkDate)] ?? 0) > 0) {
      current++;
      checkDate = DateTime(checkDate.year, checkDate.month, checkDate.day - 1);
    }

    // Longest streak
    int longest = 0;
    int temp = 0;
    final startDate = DateTime(today.year, today.month, today.day - 120);

    for (int i = 0; i <= 120; i++) {
      final d = DateTime(startDate.year, startDate.month, startDate.day + i);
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

  Color _getColorForCount(
    int count,
    bool isFuture,
    ColorScheme colorScheme,
    bool isDark,
  ) {
    if (isFuture) return Colors.transparent;
    if (count == 0) return colorScheme.surfaceContainerHighest;
    final palette = isDark ? _darkPalette : _lightPalette;
    if (count == 1) return palette[0];
    if (count == 2) return palette[1];
    if (count == 3) return palette[2];
    return palette[3];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final legendPalette = isDark ? _darkPalette : _lightPalette;
    final completionsMap = _buildCompletionsMap();
    final (currentStreak, longestStreak) = _calculateStreaks(completionsMap);

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    // End date is Sunday of current week (DST-safe calendar arithmetic)
    final daysToSunday = 7 - today.weekday;
    final endDate = DateTime(today.year, today.month, today.day + daysToSunday);
    final startDate = DateTime(
      endDate.year,
      endDate.month,
      endDate.day - (_numWeeks * 7 - 1),
    );

    final totalCompleted = widget.tasks.where((t) => t.isCompleted).length;
    final isSeriesActive = currentStreak > 0;
    final zeroSeriesMessage = ActivityHeatmap
        .zeroSeriesMessages[today.day % ActivityHeatmap.zeroSeriesMessages.length];
    final activeSeriesMessage = ActivityHeatmap.activeSeriesMessages[
        (today.day + currentStreak) % ActivityHeatmap.activeSeriesMessages.length];

    const animDuration = Duration(milliseconds: 300);

    final bannerGradientColors = isSeriesActive
        ? (isDark
            ? const [Color(0xFF451A03), Color(0xFF78350F)]
            : const [Color(0xFFFFF7ED), Color(0xFFFEF3C7)])
        : (isDark
            ? const [Color(0xFF1E293B), Color(0xFF334155)]
            : const [Color(0xFFF8FAFC), Color(0xFFF1F5F9)]);

    final bannerBorderColor = isSeriesActive
        ? (isDark ? const Color(0xFFB45309) : const Color(0xFFFDBA74))
        : (isDark ? const Color(0xFF475569) : const Color(0xFFCBD5E1));

    final bannerShadowColor = isSeriesActive
        ? const Color(0xFFEA580C).withValues(alpha: isDark ? 0.16 : 0.08)
        : Colors.black.withValues(alpha: isDark ? 0.20 : 0.05);

    final iconBgColor = isSeriesActive
        ? (isDark ? const Color(0xFF92400E) : const Color(0xFFFFEDD5))
        : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0));

    final badgeColor = isSeriesActive
        ? const Color(0xFFEA580C).withValues(alpha: isDark ? 0.20 : 0.12)
        : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B))
            .withValues(alpha: isDark ? 0.14 : 0.10);

    final badgeBorderColor = isSeriesActive
        ? const Color(0xFFEA580C).withValues(alpha: isDark ? 0.65 : 0.45)
        : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B))
            .withValues(alpha: isDark ? 0.45 : 0.35);

    final badgeTextColor = isSeriesActive
        ? (isDark ? const Color(0xFFFDBA74) : const Color(0xFFC2410C))
        : (isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569));

    final counterColor = isSeriesActive
        ? (isDark ? const Color(0xFFFED7AA) : const Color(0xFFC2410C))
        : (isDark ? const Color(0xFFE2E8F0) : const Color(0xFF334155));

    final subtitleColor = isSeriesActive
        ? (isDark ? const Color(0xFFFDBA74) : const Color(0xFF9A3412))
        : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B));

    final recordLabelColor = isSeriesActive
        ? (isDark ? const Color(0xFFFDBA74) : colorScheme.onSurfaceVariant)
        : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B));

    final recordValueColor = isSeriesActive
        ? (isDark ? const Color(0xFFFED7AA) : const Color(0xFF9A3412))
        : (isDark ? const Color(0xFFE2E8F0) : const Color(0xFF334155));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Series Banner
        AnimatedContainer(
          key: const ValueKey('series_banner_card'),
          duration: animDuration,
          curve: Curves.easeInOut,
          width: double.infinity,
          padding: const EdgeInsets.all(AppDimensions.lg),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: bannerGradientColors,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: AppDimensions.roundedLg,
            border: Border.all(
              color: bannerBorderColor,
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: bannerShadowColor,
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              AnimatedContainer(
                key: const ValueKey('series_icon'),
                duration: animDuration,
                curve: Curves.easeInOut,
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: iconBgColor,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: isSeriesActive
                      ? const Text('🔥', style: TextStyle(fontSize: 28))
                      : Icon(
                          Icons.local_fire_department_rounded,
                          size: 30,
                          color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                        ),
                ),
              ),
              const SizedBox(width: AppDimensions.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          '$currentStreak ${_dayWord(currentStreak)}',
                          style: AppTypography.displayLarge.copyWith(
                            fontSize: 22,
                            height: 1.05,
                            color: counterColor,
                            fontWeight: FontWeight.w800,
                          ),
                          textHeightBehavior: const TextHeightBehavior(
                            applyHeightToFirstAscent: false,
                            applyHeightToLastDescent: false,
                          ),
                        ),
                        const SizedBox(width: 8),
                        AnimatedContainer(
                          key: const ValueKey('series_badge'),
                          duration: animDuration,
                          curve: Curves.easeInOut,
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
                          decoration: BoxDecoration(
                            color: badgeColor,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: badgeBorderColor, width: 1),
                          ),
                          child: Text(
                            'СЕРІЯ',
                            style: TextStyle(
                              color: badgeTextColor,
                              fontSize: 10,
                              height: 1.0,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                            textHeightBehavior: const TextHeightBehavior(
                              applyHeightToFirstAscent: false,
                              applyHeightToLastDescent: false,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isSeriesActive ? activeSeriesMessage : zeroSeriesMessage,
                      style: AppTypography.bodySmall.copyWith(
                        color: subtitleColor,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'Рекорд',
                    style: AppTypography.bodySmall.copyWith(
                      fontSize: 10,
                      color: recordLabelColor,
                    ),
                  ),
                  Text(
                    '🏆 $longestStreak дн.',
                    style: AppTypography.labelLarge.copyWith(
                      color: recordValueColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppDimensions.lg),

        // 2. Activity Heatmap Card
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
                    () {
                      final label =
                          'Виконано: ${totalCompleted > 999 ? '999+' : '$totalCompleted'}';
                      final counterText = Text(
                        label,
                        style: AppTypography.bodySmall.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      );
                      if (totalCompleted <= 999) return counterText;
                      return Tooltip(
                        message: 'Всього виконано: $totalCompleted',
                        child: InkWell(
                          borderRadius: BorderRadius.circular(AppDimensions.radiusSm),
                          onTap: () {
                            HapticHelper.light();
                            ScaffoldMessenger.of(context).clearSnackBars();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                duration: const Duration(seconds: 2),
                                content: Text('Всього виконано: $totalCompleted'),
                              ),
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                            child: counterText,
                          ),
                        ),
                      );
                    }(),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Інтенсивність кольору показує кількість виконаних завдань',
                  style: AppTypography.bodySmall.copyWith(color: colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: AppDimensions.md),

                // Heatmap Calendar Grid with Weekday Labels
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Weekday labels (Пн..Нд), aligned strictly to cell row geometry
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Column(
                        children: [
                          for (final label in _weekdayLabels)
                            _WeekdayLabel(
                              label,
                              height: _cellSize,
                              verticalMargin: _cellVerticalMargin,
                            ),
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
                                        final dayDate = DateTime(
                                          startDate.year,
                                          startDate.month,
                                          startDate.day + (w * 7 + d),
                                        );
                                        final isFuture = dayDate.isAfter(today);
                                        final count = isFuture ? 0 : (completionsMap[_dateKey(dayDate)] ?? 0);
                                        final color = _getColorForCount(count, isFuture, colorScheme, isDark);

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
                                              key: ValueKey('heatmap_cell_${w}_$d'),
                                              width: _cellSize,
                                              height: _cellSize,
                                              margin: const EdgeInsets.symmetric(vertical: _cellVerticalMargin),
                                              decoration: BoxDecoration(
                                                color: color,
                                                borderRadius: BorderRadius.circular(3),
                                                border: Border.all(
                                                  color: isFuture
                                                      ? Colors.transparent
                                                      : (count > 0
                                                          ? color.withValues(alpha: 0.8)
                                                          : colorScheme.outline),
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
                    Text(
                      'Менше',
                      style: AppTypography.bodySmall.copyWith(
                        fontSize: 10,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 4),
                    _LegendBox(colorScheme.surfaceContainerHighest, hasBorder: true),
                    for (final c in legendPalette) _LegendBox(c),
                    const SizedBox(width: 4),
                    Text(
                      'Більше',
                      style: AppTypography.bodySmall.copyWith(
                        fontSize: 10,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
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
  final double height;
  final double verticalMargin;

  const _WeekdayLabel(
    this.text, {
    required this.height,
    required this.verticalMargin,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      margin: EdgeInsets.symmetric(vertical: verticalMargin),
      alignment: Alignment.centerRight,
      child: text.isEmpty
          ? null
          : Text(
              text,
              style: TextStyle(
                fontSize: 9.5,
                height: 1.0,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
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
        border: hasBorder
            ? Border.all(color: Theme.of(context).colorScheme.outline, width: 0.6)
            : null,
      ),
    );
  }
}
