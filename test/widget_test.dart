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

  testWidgets('Navigating to Profile renders Streak banner and Heatmap', (WidgetTester tester) async {
    await tester.pumpWidget(const ProfPracTodoApp());
    await tester.pumpAndSettle(const Duration(seconds: 1));

    // Tap on the Profile navigation destination
    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle(const Duration(seconds: 1));

    // Verify Profile elements
    expect(find.text('Профіль та аналітика'), findsOneWidget);
    expect(find.text('СТРІК'), findsOneWidget);
    expect(find.text('Активність (Heatmap)'), findsOneWidget);
    expect(find.text('Менше'), findsOneWidget);
    expect(find.text('Більше'), findsOneWidget);
  });
}
