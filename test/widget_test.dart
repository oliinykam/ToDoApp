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
}
