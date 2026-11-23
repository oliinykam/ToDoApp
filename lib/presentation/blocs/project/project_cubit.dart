import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

import '../../../data/local/dao/project_tag_dao.dart';
import '../../../data/sync/sync_queue_manager.dart';
import '../../../domain/mock/mock_data.dart';
import '../../../domain/models/project_model.dart';
import '../../../domain/repositories/i_sync_notification.dart';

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
  final ProjectDao? _projectDao;
  final ISyncManager? _syncManager;
  String _userId;
  StreamSubscription<void>? _projectsSyncSubscription;

  ProjectCubit({
    ProjectDao? projectDao,
    ISyncManager? syncManager,
    String userId = 'u-andrii',
  })  : _projectDao = projectDao,
        _syncManager = syncManager,
        _userId = userId,
        super(ProjectState(
          projects: MockData.initialProjects,
          selectedProjectId: null,
        )) {
    if (_projectDao != null) {
      loadProjects();
    }
    _listenToSyncUpdates();
  }

  void _listenToSyncUpdates() {
    final sync = _syncManager;
    if (sync is SyncQueueManager) {
      _projectsSyncSubscription = sync.onProjectsUpdated.listen((_) {
        loadProjects();
      });
    }
  }

  void _scheduleSyncIfNeeded() {
    if (_userId.isNotEmpty && !_userId.startsWith('guest-')) {
      _syncManager?.scheduleSync(_userId, projectsDirty: true);
    }
  }

  Future<void> loadProjects() async {
    final dao = _projectDao;
    if (dao == null) return;
    try {
      final rows = await dao.getProjectsForUser(_userId);
      if (rows.isEmpty && !_userId.startsWith('guest-')) {
        for (final p in MockData.initialProjects) {
          await dao.insertProject({
            'project_id': p.id,
            'user_id': _userId,
            'name': p.name,
            'color_hex': p.colorHex,
            'icon_name': p.iconName,
            'is_default': p.isDefault ? 1 : 0,
          });
        }
        final seededRows = await dao.getProjectsForUser(_userId);
        final loaded = seededRows.map(_mapRowToProject).toList();
        emit(state.copyWith(projects: loaded));
        _scheduleSyncIfNeeded();
      } else {
        final loaded = rows.map(_mapRowToProject).toList();
        emit(state.copyWith(projects: loaded));
      }
    } catch (_) {}
  }

  ProjectModel _mapRowToProject(Map<String, dynamic> row) {
    return ProjectModel(
      id: row['project_id'] as String,
      name: row['name'] as String,
      colorHex: row['color_hex'] as String? ?? '#2563EB',
      iconName: row['icon_name'] as String? ?? 'folder',
      isDefault: (row['is_default'] as int? ?? 0) == 1,
    );
  }

  void selectProject(String? projectId) {
    if (projectId == null || state.selectedProjectId == projectId) {
      emit(state.copyWith(clearSelection: true));
    } else {
      emit(state.copyWith(selectedProjectId: projectId));
    }
  }

  Future<void> addProject({
    required String name,
    required String colorHex,
    String iconName = 'folder',
  }) async {
    final newProject = ProjectModel(
      id: _uuid.v4(),
      name: name,
      colorHex: colorHex,
      iconName: iconName,
      orderIndex: state.projects.length,
    );

    final updated = List<ProjectModel>.from(state.projects)..add(newProject);
    emit(state.copyWith(projects: updated));

    final dao = _projectDao;
    if (dao != null) {
      await dao.insertProject({
        'project_id': newProject.id,
        'user_id': _userId,
        'name': newProject.name,
        'color_hex': newProject.colorHex,
        'icon_name': newProject.iconName,
        'is_default': 0,
      });
      _scheduleSyncIfNeeded();
    }
  }

  Future<void> deleteProject(String projectId) async {
    final updated = state.projects.where((p) => p.id != projectId).toList();
    emit(state.copyWith(
      projects: updated,
      clearSelection: state.selectedProjectId == projectId,
    ));

    final dao = _projectDao;
    if (dao != null) {
      await dao.deleteProject(projectId, userId: _userId);
      _scheduleSyncIfNeeded();
    }
  }

  Future<void> deleteAllProjects() async {
    final dao = _projectDao;
    if (dao != null) {
      for (final p in state.projects) {
        await dao.deleteProject(p.id, userId: _userId);
      }
      _scheduleSyncIfNeeded();
    }

    emit(state.copyWith(
      projects: const [],
      clearSelection: true,
    ));
  }

  Future<void> switchUser(String newUserId) async {
    _userId = newUserId;
    if (_projectDao != null) {
      await loadProjects();
    }
  }

  @override
  Future<void> close() {
    _projectsSyncSubscription?.cancel();
    return super.close();
  }
}
