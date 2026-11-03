import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prof_prac_todo/presentation/blocs/project/project_cubit.dart';
import 'package:prof_prac_todo/presentation/blocs/task/task_cubit.dart';
import 'package:prof_prac_todo/presentation/screens/projects/projects_screen.dart';

Widget _buildTestableProjectsScreen({
  required ProjectCubit projectCubit,
  required TaskCubit taskCubit,
  VoidCallback? onNavigateToTasks,
}) {
  return MultiBlocProvider(
    providers: [
      BlocProvider<ProjectCubit>.value(value: projectCubit),
      BlocProvider<TaskCubit>.value(value: taskCubit),
    ],
    child: MaterialApp(
      home: ProjectsScreen(onNavigateToTasks: onNavigateToTasks),
    ),
  );
}

void main() {
  group('ProjectsScreen Widget Tests', () {
    late ProjectCubit projectCubit;
    late TaskCubit taskCubit;

    setUp(() {
      projectCubit = ProjectCubit();
      taskCubit = TaskCubit();
    });

    testWidgets('Renders projects list and action buttons', (tester) async {
      await tester.pumpWidget(_buildTestableProjectsScreen(
        projectCubit: projectCubit,
        taskCubit: taskCubit,
      ));
      await tester.pumpAndSettle();

      expect(find.text('Проєкти та категорії'), findsOneWidget);
      expect(find.byIcon(Icons.add), findsWidgets);
      expect(find.byIcon(Icons.delete_sweep_outlined), findsOneWidget);

      // Verify default projects are rendered
      expect(find.text('Навчання'), findsOneWidget);
      expect(find.text('Робочі проєкти'), findsOneWidget);
    });

    testWidgets('Tapping on a category card expands the short list of tasks', (tester) async {
      await tester.pumpWidget(_buildTestableProjectsScreen(
        projectCubit: projectCubit,
        taskCubit: taskCubit,
      ));
      await tester.pumpAndSettle();

      // Before tap, short list is collapsed
      expect(find.textContaining('Короткий список'), findsNothing);

      // Tap on "Навчання" card
      await tester.tap(find.text('Навчання'));
      await tester.pumpAndSettle();

      // After tap, short list is expanded
      expect(find.textContaining('Короткий список'), findsOneWidget);
      expect(find.text('Шторка'), findsOneWidget);
      expect(find.text('Додати завдання'), findsWidgets);
    });

    testWidgets('Tapping delete on a project shows confirmation dialog', (tester) async {
      await tester.pumpWidget(_buildTestableProjectsScreen(
        projectCubit: projectCubit,
        taskCubit: taskCubit,
      ));
      await tester.pumpAndSettle();

      // Tap first delete button (which is on 'Навчання', previously locked default project)
      final deleteButtons = find.byIcon(Icons.delete_outline);
      expect(deleteButtons, findsWidgets);

      await tester.tap(deleteButtons.first);
      await tester.pumpAndSettle();

      expect(find.text('Видалити проєкт?'), findsOneWidget);
      expect(find.text('Скасувати'), findsOneWidget);
      expect(find.text('Видалити'), findsOneWidget);

      // Confirm deletion
      await tester.tap(find.text('Видалити'));
      await tester.pumpAndSettle();

      expect(find.text('Навчання'), findsNothing);
    });

    testWidgets('Tapping delete all projects button shows confirmation and clears projects', (tester) async {
      await tester.pumpWidget(_buildTestableProjectsScreen(
        projectCubit: projectCubit,
        taskCubit: taskCubit,
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.delete_sweep_outlined));
      await tester.pumpAndSettle();

      expect(find.text('Видалити всі проєкти?'), findsOneWidget);
      expect(find.text('Видалити всі'), findsOneWidget);

      // Confirm delete all
      await tester.tap(find.text('Видалити всі'));
      await tester.pumpAndSettle();

      // Should show EmptyStateView
      expect(find.text('Немає проєктів'), findsOneWidget);
      expect(find.byIcon(Icons.folder_off_outlined), findsOneWidget);
    });
  });
}

