import 'package:flutter_test/flutter_test.dart';
import 'package:prof_prac_todo/presentation/blocs/project/project_cubit.dart';

void main() {
  group('ProjectCubit Tests', () {
    late ProjectCubit cubit;

    setUp(() {
      cubit = ProjectCubit();
    });

    test('Initial state loads default mock projects', () {
      expect(cubit.state.projects.isNotEmpty, true);
      expect(cubit.state.selectedProjectId, isNull);
    });

    test('selectProject sets and toggles selection', () {
      final firstProjectId = cubit.state.projects.first.id;

      cubit.selectProject(firstProjectId);
      expect(cubit.state.selectedProjectId, firstProjectId);
      expect(cubit.state.selectedProject?.id, firstProjectId);

      // Toggling same project clears selection
      cubit.selectProject(firstProjectId);
      expect(cubit.state.selectedProjectId, isNull);
    });

    test('addProject adds a new project to the list', () {
      final initialCount = cubit.state.projects.length;

      cubit.addProject(name: 'Новий тестовий проєкт', colorHex: '#2563EB');

      expect(cubit.state.projects.length, initialCount + 1);
      expect(cubit.state.projects.last.name, 'Новий тестовий проєкт');
      expect(cubit.state.projects.last.colorHex, '#2563EB');
    });

    test('deleteProject removes specified project (including default ones)', () {
      // Find default project 'p1'
      final defaultProject = cubit.state.projects.firstWhere((p) => p.isDefault);
      final initialCount = cubit.state.projects.length;

      cubit.selectProject(defaultProject.id);
      expect(cubit.state.selectedProjectId, defaultProject.id);

      cubit.deleteProject(defaultProject.id);

      expect(cubit.state.projects.length, initialCount - 1);
      expect(cubit.state.projects.any((p) => p.id == defaultProject.id), false);
      // Clears selection if deleted project was selected
      expect(cubit.state.selectedProjectId, isNull);
    });

    test('deleteAllProjects clears all projects and selection', () {
      expect(cubit.state.projects.isNotEmpty, true);
      cubit.selectProject(cubit.state.projects.first.id);

      cubit.deleteAllProjects();

      expect(cubit.state.projects.isEmpty, true);
      expect(cubit.state.selectedProjectId, isNull);
    });
  });
}

