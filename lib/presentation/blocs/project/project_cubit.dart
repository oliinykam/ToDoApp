import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';
import '../../../domain/mock/mock_data.dart';
import '../../../domain/models/project_model.dart';

class ProjectState {
  final List<ProjectModel> projects;
  final String? selectedProjectId;

  const ProjectState({
    required this.projects,
    this.selectedProjectId,
  });

  ProjectModel? get selectedProject {
    if (selectedProjectId == null) return null;
    try {
      return projects.firstWhere((p) => p.id == selectedProjectId);
    } catch (_) {
      return null;
    }
  }

  ProjectState copyWith({
    List<ProjectModel>? projects,
    String? selectedProjectId,
    bool clearSelection = false,
  }) {
    return ProjectState(
      projects: projects ?? this.projects,
      selectedProjectId:
          clearSelection ? null : (selectedProjectId ?? this.selectedProjectId),
    );
  }
}

class ProjectCubit extends Cubit<ProjectState> {
  static const _uuid = Uuid();

  ProjectCubit()
      : super(ProjectState(
          projects: MockData.initialProjects,
          selectedProjectId: null,
        ));

  void selectProject(String? projectId) {
    if (projectId == null || state.selectedProjectId == projectId) {
      emit(state.copyWith(clearSelection: true));
    } else {
      emit(state.copyWith(selectedProjectId: projectId));
    }
  }

  void addProject({
    required String name,
    required String colorHex,
    String iconName = 'folder',
  }) {
    final newProject = ProjectModel(
      id: _uuid.v4(),
      name: name,
      colorHex: colorHex,
      iconName: iconName,
      orderIndex: state.projects.length,
    );

    final updated = List<ProjectModel>.from(state.projects)..add(newProject);
    emit(state.copyWith(projects: updated));
  }

  void deleteProject(String projectId) {
    final updated = state.projects.where((p) => p.id != projectId).toList();
    emit(state.copyWith(
      projects: updated,
      clearSelection: state.selectedProjectId == projectId,
    ));
  }

  void deleteAllProjects() {
    emit(state.copyWith(
      projects: const [],
      clearSelection: true,
    ));
  }
}
