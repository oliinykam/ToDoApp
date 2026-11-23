import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prof_prac_todo/core/theme/app_theme.dart';
import 'package:prof_prac_todo/domain/models/task_model.dart';
import 'package:prof_prac_todo/presentation/widgets/analytics/activity_heatmap.dart';

void main() {
  group('ActivityHeatmap Widget Tests', () {
    testWidgets('Renders updated caption without GitHub reference and keeps required labels', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: ActivityHeatmap(tasks: []),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('GitHub'), findsNothing);
      expect(
        find.text('Інтенсивність кольору показує кількість виконаних завдань'),
        findsOneWidget,
      );
      expect(find.text('Активність (Heatmap)'), findsOneWidget);
      expect(find.text('Менше'), findsOneWidget);
      expect(find.text('Більше'), findsOneWidget);
    });

    testWidgets('Renders alternating weekday labels vertically aligned with heatmap rows', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: ActivityHeatmap(tasks: []),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      for (final hidden in ['Вт', 'Чт', 'Сб']) {
        expect(find.text(hidden), findsNothing);
      }

      const expectedRows = {
        'Пн': 0,
        'Ср': 2,
        'Пт': 4,
        'Нд': 6,
      };
      for (final entry in expectedRows.entries) {
        final labelFinder = find.text(entry.key);
        final cellFinder = find.byKey(ValueKey('heatmap_cell_0_${entry.value}'));

        expect(labelFinder, findsOneWidget);
        expect(cellFinder, findsOneWidget);

        final labelCenterY = tester.getCenter(labelFinder).dy;
        final cellCenterY = tester.getCenter(cellFinder).dy;
        expect(
          (labelCenterY - cellCenterY).abs(),
          lessThanOrEqualTo(1.0),
          reason:
              'Label ${entry.key} center Y ($labelCenterY) should align with row ${entry.value} cell center Y ($cellCenterY)',
        );
      }
    });

    testWidgets('Renders cleanly in both light and dark themes with expected intensity palettes', (tester) async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 10, 0);
      final tasks = [
        TaskModel(
          id: 'h-1',
          title: 'Completed today',
          status: 'completed',
          completedAt: today,
        ),
      ];

      // Light theme check
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: ActivityHeatmap(tasks: tasks),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final lightTodayRow = today.weekday - 1;
      final lightCell = tester.widget<Container>(find.byKey(ValueKey('heatmap_cell_13_$lightTodayRow')));
      final lightDecoration = lightCell.decoration! as BoxDecoration;
      expect(lightDecoration.color, const Color(0xFFA7F3D0));

      // Dark theme check
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: ActivityHeatmap(tasks: tasks),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final darkCell = tester.widget<Container>(find.byKey(ValueKey('heatmap_cell_13_$lightTodayRow')));
      final darkDecoration = darkCell.decoration! as BoxDecoration;
      expect(darkDecoration.color, const Color(0xFF064E3B));
    });

    testWidgets('Displays normal completed counter as Виконано: N without завдань', (tester) async {
      final tasks = [
        TaskModel(id: 'c-1', title: 'Task 1', status: 'completed'),
        TaskModel(id: 'c-2', title: 'Task 2', status: 'completed'),
        TaskModel(id: 'c-3', title: 'Task 3', status: 'todo'),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: ActivityHeatmap(tasks: tasks),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Виконано: 2'), findsOneWidget);
      expect(find.textContaining('Всього:'), findsNothing);
      expect(find.textContaining('2 завдань'), findsNothing);
    });

    testWidgets('Caps completed counter at 999+ and shows exact count in SnackBar when tapped',
        (tester) async {
      final tasks = List.generate(
        1005,
        (i) => TaskModel(id: 'bulk-$i', title: 'Task $i', status: 'completed'),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: ActivityHeatmap(tasks: tasks),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Виконано: 999+'), findsOneWidget);

      await tester.tap(find.text('Виконано: 999+'));
      await tester.pumpAndSettle();

      expect(find.text('Всього виконано: 1005'), findsOneWidget);
    });
  });

  group('Series Banner Widget Tests', () {
    Widget wrapHeatmap({
      required List<TaskModel> tasks,
      required ThemeData theme,
    }) {
      return MaterialApp(
        theme: theme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: ActivityHeatmap(tasks: tasks),
          ),
        ),
      );
    }

    TaskModel completedTask(String id, DateTime completedAt) {
      return TaskModel(
        id: id,
        title: 'Task $id',
        status: 'completed',
        completedAt: completedAt,
      );
    }

    List<TaskModel> buildConsecutiveDayTasks(int days, {DateTime? anchor}) {
      final now = anchor ?? DateTime.now();
      return List.generate(days, (i) {
        final day = DateTime(now.year, now.month, now.day - i, 12, 0);
        return completedTask('streak-$i', day);
      });
    }

    testWidgets('Inactive (0 days) renders gray state and СЕРІЯ terminology in Light & Dark themes',
        (tester) async {
      // Light theme
      await tester.pumpWidget(wrapHeatmap(tasks: const [], theme: AppTheme.lightTheme));
      await tester.pumpAndSettle();

      expect(find.text('СЕРІЯ'), findsOneWidget);
      expect(find.text('СТРІК'), findsNothing);
      expect(find.textContaining('стрік'), findsNothing);
      expect(find.textContaining('Стрік'), findsNothing);
      expect(find.text('0 днів'), findsOneWidget);
      expect(find.text('🏆 0 дн.'), findsOneWidget);
      expect(find.text('🔥'), findsNothing);

      final lightCard = tester.widget<AnimatedContainer>(
        find.byKey(const ValueKey('series_banner_card')),
      );
      final lightCardDeco = lightCard.decoration! as BoxDecoration;
      expect(
        (lightCardDeco.gradient! as LinearGradient).colors,
        const [Color(0xFFF8FAFC), Color(0xFFF1F5F9)],
      );
      expect(
        (lightCardDeco.border! as Border).top.color,
        const Color(0xFFCBD5E1),
      );
      expect(
        lightCardDeco.boxShadow!.first.color,
        isNot(const Color(0xFFEA580C).withValues(alpha: 0.08)),
      );

      final lightIconContainer = tester.widget<AnimatedContainer>(
        find.byKey(const ValueKey('series_icon')),
      );
      expect(
        (lightIconContainer.decoration! as BoxDecoration).color,
        const Color(0xFFE2E8F0),
      );
      final lightFlameIcon = tester.widget<Icon>(
        find.descendant(
          of: find.byKey(const ValueKey('series_icon')),
          matching: find.byIcon(Icons.local_fire_department_rounded),
        ),
      );
      expect(lightFlameIcon.color, const Color(0xFF64748B));

      final lightBadge = tester.widget<AnimatedContainer>(
        find.byKey(const ValueKey('series_badge')),
      );
      final lightBadgeDeco = lightBadge.decoration! as BoxDecoration;
      expect(lightBadgeDeco.borderRadius, BorderRadius.circular(6));
      expect(
        lightBadgeDeco.color,
        const Color(0xFF64748B).withValues(alpha: 0.10),
      );
      expect(
        (lightBadgeDeco.border! as Border).top.color,
        const Color(0xFF64748B).withValues(alpha: 0.35),
      );
      final lightBadgeText = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const ValueKey('series_badge')),
          matching: find.text('СЕРІЯ'),
        ),
      );
      expect(lightBadgeText.style?.color, const Color(0xFF475569));
      expect(
        (tester.getCenter(find.text('0 днів')).dy -
                tester.getCenter(find.byKey(const ValueKey('series_badge'))).dy)
            .abs(),
        lessThanOrEqualTo(1.5),
      );

      final zeroMessageText = tester.widgetList<Text>(find.byType(Text)).firstWhere(
            (t) => ActivityHeatmap.zeroSeriesMessages.contains(t.data),
          );
      expect(ActivityHeatmap.zeroSeriesMessages, contains(zeroMessageText.data));

      // Dark theme
      await tester.pumpWidget(wrapHeatmap(tasks: const [], theme: AppTheme.darkTheme));
      await tester.pumpAndSettle();

      final darkCard = tester.widget<AnimatedContainer>(
        find.byKey(const ValueKey('series_banner_card')),
      );
      final darkCardDeco = darkCard.decoration! as BoxDecoration;
      expect(
        (darkCardDeco.gradient! as LinearGradient).colors,
        const [Color(0xFF1E293B), Color(0xFF334155)],
      );
      expect(
        (darkCardDeco.border! as Border).top.color,
        const Color(0xFF475569),
      );

      final darkIconContainer = tester.widget<AnimatedContainer>(
        find.byKey(const ValueKey('series_icon')),
      );
      expect(
        (darkIconContainer.decoration! as BoxDecoration).color,
        const Color(0xFF334155),
      );
      final darkFlameIcon = tester.widget<Icon>(
        find.descendant(
          of: find.byKey(const ValueKey('series_icon')),
          matching: find.byIcon(Icons.local_fire_department_rounded),
        ),
      );
      expect(darkFlameIcon.color, const Color(0xFF94A3B8));

      final darkBadge = tester.widget<AnimatedContainer>(
        find.byKey(const ValueKey('series_badge')),
      );
      final darkBadgeDeco = darkBadge.decoration! as BoxDecoration;
      expect(darkBadgeDeco.borderRadius, BorderRadius.circular(6));
      expect(
        darkBadgeDeco.color,
        const Color(0xFF94A3B8).withValues(alpha: 0.14),
      );
      expect(
        (darkBadgeDeco.border! as Border).top.color,
        const Color(0xFF94A3B8).withValues(alpha: 0.45),
      );
      final darkBadgeText = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const ValueKey('series_badge')),
          matching: find.text('СЕРІЯ'),
        ),
      );
      expect(darkBadgeText.style?.color, const Color(0xFFCBD5E1));
    });

    testWidgets(
        'Dynamic transitions: 0 -> 1 (gray to orange with UTC timestamp), stays orange on 2+, and 1 -> 0 returns to gray',
        (tester) async {
      // 1) Start at 0 (gray)
      await tester.pumpWidget(wrapHeatmap(tasks: const [], theme: AppTheme.lightTheme));
      await tester.pumpAndSettle();

      expect(find.text('0 днів'), findsOneWidget);
      expect(find.byIcon(Icons.local_fire_department_rounded), findsOneWidget);
      expect(find.text('🔥'), findsNothing);

      // 2) Complete a task today (with UTC timestamp) -> transitions 0 -> 1 (orange)
      final now = DateTime.now();
      final todayLocalNoon = DateTime(now.year, now.month, now.day, 12, 0);
      final todayUtc = todayLocalNoon.toUtc();

      await tester.pumpWidget(
        wrapHeatmap(
          tasks: [completedTask('t-today', todayUtc)],
          theme: AppTheme.lightTheme,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('1 день'), findsOneWidget);
      expect(find.text('🏆 1 дн.'), findsOneWidget);
      expect(find.text('Ти щодня закриваєш завдання! Не зупиняйся.'), findsNothing);
      final activeMessage1 = tester.widgetList<Text>(find.byType(Text)).firstWhere(
            (t) => ActivityHeatmap.activeSeriesMessages.contains(t.data),
          );
      expect(ActivityHeatmap.activeSeriesMessages, contains(activeMessage1.data));
      expect(find.text('🔥'), findsOneWidget);
      expect(find.byIcon(Icons.local_fire_department_rounded), findsNothing);

      final activeCard = tester.widget<AnimatedContainer>(
        find.byKey(const ValueKey('series_banner_card')),
      );
      final activeCardDeco = activeCard.decoration! as BoxDecoration;
      expect(
        (activeCardDeco.gradient! as LinearGradient).colors,
        const [Color(0xFFFFF7ED), Color(0xFFFEF3C7)],
      );
      expect(
        (activeCardDeco.border! as Border).top.color,
        const Color(0xFFFDBA74),
      );
      final activeBadge = tester.widget<AnimatedContainer>(
        find.byKey(const ValueKey('series_badge')),
      );
      final activeBadgeDeco = activeBadge.decoration! as BoxDecoration;
      expect(activeBadgeDeco.borderRadius, BorderRadius.circular(6));
      expect(
        activeBadgeDeco.color,
        const Color(0xFFEA580C).withValues(alpha: 0.12),
      );
      expect(
        (activeBadgeDeco.border! as Border).top.color,
        const Color(0xFFEA580C).withValues(alpha: 0.45),
      );
      final activeBadgeText = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const ValueKey('series_badge')),
          matching: find.text('СЕРІЯ'),
        ),
      );
      expect(activeBadgeText.style?.color, const Color(0xFFC2410C));
      expect(
        (tester.getCenter(find.text('1 день')).dy -
                tester.getCenter(find.byKey(const ValueKey('series_badge'))).dy)
            .abs(),
        lessThanOrEqualTo(1.5),
      );

      // 3) 2+ days stays orange
      await tester.pumpWidget(
        wrapHeatmap(
          tasks: buildConsecutiveDayTasks(2),
          theme: AppTheme.darkTheme,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('2 дні'), findsOneWidget);
      expect(find.text('🏆 2 дн.'), findsOneWidget);
      expect(find.text('Ти щодня закриваєш завдання! Не зупиняйся.'), findsNothing);
      final activeMessage2 = tester.widgetList<Text>(find.byType(Text)).firstWhere(
            (t) => ActivityHeatmap.activeSeriesMessages.contains(t.data),
          );
      expect(ActivityHeatmap.activeSeriesMessages, contains(activeMessage2.data));
      expect(find.text('🔥'), findsOneWidget);

      final darkActiveCard = tester.widget<AnimatedContainer>(
        find.byKey(const ValueKey('series_banner_card')),
      );
      final darkActiveDeco = darkActiveCard.decoration! as BoxDecoration;
      expect(
        (darkActiveDeco.gradient! as LinearGradient).colors,
        const [Color(0xFF451A03), Color(0xFF78350F)],
      );
      final darkActiveBadge = tester.widget<AnimatedContainer>(
        find.byKey(const ValueKey('series_badge')),
      );
      final darkActiveBadgeDeco = darkActiveBadge.decoration! as BoxDecoration;
      expect(darkActiveBadgeDeco.borderRadius, BorderRadius.circular(6));
      expect(
        darkActiveBadgeDeco.color,
        const Color(0xFFEA580C).withValues(alpha: 0.20),
      );
      expect(
        (darkActiveBadgeDeco.border! as Border).top.color,
        const Color(0xFFEA580C).withValues(alpha: 0.65),
      );
      final darkActiveBadgeText = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const ValueKey('series_badge')),
          matching: find.text('СЕРІЯ'),
        ),
      );
      expect(darkActiveBadgeText.style?.color, const Color(0xFFFDBA74));
      expect(
        (tester.getCenter(find.text('2 дні')).dy -
                tester.getCenter(find.byKey(const ValueKey('series_badge'))).dy)
            .abs(),
        lessThanOrEqualTo(1.5),
      );

      // 4) Reset back to 0 -> returns to gray
      await tester.pumpWidget(
        wrapHeatmap(
          tasks: [
            TaskModel(id: 't-today', title: 'Uncompleted', status: 'todo'),
          ],
          theme: AppTheme.lightTheme,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('0 днів'), findsOneWidget);
      expect(find.byIcon(Icons.local_fire_department_rounded), findsOneWidget);
      expect(find.text('🔥'), findsNothing);
      final resetBadge = tester.widget<AnimatedContainer>(
        find.byKey(const ValueKey('series_badge')),
      );
      final resetBadgeDeco = resetBadge.decoration! as BoxDecoration;
      expect(resetBadgeDeco.borderRadius, BorderRadius.circular(6));
      expect(
        resetBadgeDeco.color,
        const Color(0xFF64748B).withValues(alpha: 0.10),
      );
    });

    testWidgets('Displays accurate record when past streak exists and pluralizes Ukrainian days properly',
        (tester) async {
      final now = DateTime.now();
      // 4-day streak ending 5 days ago -> currentStreak = 0, longestStreak = 4
      final pastTasks = List.generate(4, (i) {
        final day = DateTime(now.year, now.month, now.day - 5 - i, 14, 0);
        return completedTask('past-$i', day);
      });

      await tester.pumpWidget(wrapHeatmap(tasks: pastTasks, theme: AppTheme.lightTheme));
      await tester.pumpAndSettle();

      expect(find.text('0 днів'), findsOneWidget);
      expect(find.text('🏆 4 дн.'), findsOneWidget);
      expect(find.byIcon(Icons.local_fire_department_rounded), findsOneWidget);

      // Check pluralization for 5, 11, 21, 22 days
      final expectedLabels = {
        5: '5 днів',
        11: '11 днів',
        21: '21 день',
        22: '22 дні',
      };
      for (final entry in expectedLabels.entries) {
        await tester.pumpWidget(
          wrapHeatmap(
            tasks: buildConsecutiveDayTasks(entry.key),
            theme: AppTheme.lightTheme,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(entry.value), findsOneWidget);
        expect(find.text('🏆 ${entry.key} дн.'), findsOneWidget);
        expect(find.text('🔥'), findsOneWidget);
      }
    });
  });
}
