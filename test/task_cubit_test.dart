import 'package:flutter_test/flutter_test.dart';
import 'package:prof_prac_todo/domain/models/task_model.dart';
import 'package:prof_prac_todo/presentation/blocs/task/task_cubit.dart';

void main() {
  group('TaskCubit Tests', () {
    late TaskCubit cubit;

    setUp(() {
      cubit = TaskCubit();
    });

    test('Initial state loads mock tasks', () {
      expect(cubit.state.tasks.isNotEmpty, true);
      expect(cubit.state.activeTab, TaskFilterTab.all);
    });

    test('Toggle completion marks task as completed optimistically', () {
      final firstTask = cubit.state.tasks.first;
      final wasCompleted = firstTask.isCompleted;

      cubit.toggleTaskCompletion(firstTask.id);

      final updated = cubit.state.tasks.firstWhere((t) => t.id == firstTask.id);
      expect(updated.isCompleted, !wasCompleted);
      expect(updated.syncStatus, 'pending');
    });

    test('Pin toggle toggles isPinned flag', () {
      final firstTask = cubit.state.tasks.first;
      final wasPinned = firstTask.isPinned;

      cubit.togglePinTask(firstTask.id);

      final updated = cubit.state.tasks.firstWhere((t) => t.id == firstTask.id);
      expect(updated.isPinned, !wasPinned);
    });

    test('Delete task removes task and stores lastDeletedTask for undo', () {
      final firstTask = cubit.state.tasks.first;

      cubit.deleteTask(firstTask.id);

      expect(cubit.state.tasks.any((t) => t.id == firstTask.id), false);
      expect(cubit.state.lastDeletedTask?.id, firstTask.id);

      // Undo
      cubit.undoDelete();
      expect(cubit.state.tasks.any((t) => t.id == firstTask.id), true);
    });

    test('Filter tab switches properly', () {
      cubit.setFilterTab(TaskFilterTab.completed);
      expect(cubit.state.activeTab, TaskFilterTab.completed);
      expect(cubit.state.visibleTasks.every((t) => t.isCompleted), true);
    });

    test('Search query filters tasks', () {
      cubit.setSearchQuery('лабораторної');
      expect(cubit.state.visibleTasks.length, 1);
      expect(cubit.state.visibleTasks.first.title.contains('лабораторної'), true);
    });

    test('Project filter can be set and cleared by passing null', () {
      cubit.setProjectFilter('p1');
      expect(cubit.state.selectedProjectId, 'p1');
      expect(cubit.state.visibleTasks.every((t) => t.projectId == 'p1'), true);

      // Clearing with null (e.g. clicking "Усі проєкти")
      cubit.setProjectFilter(null);
      expect(cubit.state.selectedProjectId, isNull);
    });

    test('Project filter can be toggled off by passing same id', () {
      cubit.setProjectFilter('p2');
      expect(cubit.state.selectedProjectId, 'p2');

      // Toggling off
      cubit.setProjectFilter('p2');
      expect(cubit.state.selectedProjectId, isNull);
    });

    test('Save task adds new task to list', () {
      final initialCount = cubit.state.tasks.length;
      final newTask = TaskModel(
        id: 'new-test-id',
        title: 'Нова тестова задача',
        priority: 'high',
      );

      cubit.saveTask(newTask);

      expect(cubit.state.tasks.length, initialCount + 1);
      expect(cubit.state.tasks.first.title, 'Нова тестова задача');
    });

    test('unassignProjectFromTasks clears project reference from matching tasks', () {
      final taskWithProject = cubit.state.tasks.firstWhere((t) => t.projectId != null);
      final targetProjectId = taskWithProject.projectId!;

      cubit.setProjectFilter(targetProjectId);
      expect(cubit.state.selectedProjectId, targetProjectId);

      cubit.unassignProjectFromTasks(targetProjectId);

      expect(cubit.state.selectedProjectId, isNull);
      expect(cubit.state.tasks.any((t) => t.projectId == targetProjectId), false);
    });

    test('unassignAllProjectsFromTasks clears all project references from tasks', () {
      expect(cubit.state.tasks.any((t) => t.projectId != null), true);

      cubit.unassignAllProjectsFromTasks();

      expect(cubit.state.selectedProjectId, isNull);
      expect(cubit.state.tasks.every((t) => t.projectId == null), true);
    });
  });
}
