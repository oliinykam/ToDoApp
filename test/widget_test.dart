import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prof_prac_todo/main.dart';

void main() {
  testWidgets('App renders Home dashboard smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const ProfPracTodoApp());
    await tester.pumpAndSettle(const Duration(seconds: 1));

    // Verify header elements
    expect(find.text('Мої завдання'), findsOneWidget);
    expect(find.text('Нове завдання'), findsOneWidget);
  });

  testWidgets('Navigating to Profile renders Series banner and Heatmap', (WidgetTester tester) async {
    await tester.pumpWidget(const ProfPracTodoApp());
    await tester.pumpAndSettle(const Duration(seconds: 1));

    // Tap on the Profile navigation destination
    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle(const Duration(seconds: 1));

    // Verify Profile elements
    expect(find.text('Профіль та аналітика'), findsOneWidget);
    expect(find.text('СЕРІЯ'), findsOneWidget);
    expect(find.text('СТРІК'), findsNothing);
    expect(find.text('Активність (Heatmap)'), findsOneWidget);
    expect(find.text('Менше'), findsOneWidget);
    expect(find.text('Більше'), findsOneWidget);
  });

  testWidgets('Task cards render star icon and tapping toggles pin state', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(const ProfPracTodoApp());
    await tester.pumpAndSettle(const Duration(seconds: 1));

    // Check that star icons exist for pinned and unpinned tasks
    expect(find.byIcon(Icons.star_rounded), findsWidgets);
    expect(find.byIcon(Icons.star_outline_rounded), findsWidgets);

    // Initial count of pinned star icons
    final initialPinnedCount = tester.widgetList(find.byIcon(Icons.star_rounded)).length;

    // Tap on the first pinned star icon to unpin it
    await tester.tap(find.byIcon(Icons.star_rounded).first);
    await tester.pumpAndSettle(const Duration(seconds: 1));

    // The pinned count should have decreased by 1
    final newPinnedCount = tester.widgetList(find.byIcon(Icons.star_rounded)).length;
    expect(newPinnedCount, equals(initialPinnedCount - 1));
  });
}
