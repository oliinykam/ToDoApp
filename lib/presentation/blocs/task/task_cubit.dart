import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';
import '../../../data/repositories/task_repository.dart';
import '../../../domain/mock/mock_data.dart';
import '../../../domain/models/task_model.dart';
import '../../../domain/repositories/i_sync_notification.dart';
import '../../../domain/repositories/i_task_repository.dart';

enum TaskFilterTab { all, today, scheduled, completed, overdue }

enum TaskSortOption { byDeadline, byPriority, alphabetical, newestFirst }

class TaskState {
  final List<TaskModel> tasks;
  final TaskFilterTab activeTab;
  final String? selectedProjectId;
  final String? selectedPriority;
  final String searchQuery;
  final TaskSortOption sortBy;
  final TaskModel? lastDeletedTask;

  const TaskState({
    required this.tasks,
    this.activeTab = TaskFilterTab.all,
    this.selectedProjectId,
    this.selectedPriority,
    this.searchQuery = '',
    this.sortBy = TaskSortOption.byDeadline,
    this.lastDeletedTask,
  });

  // Analytics counts
  int get totalCount => tasks.length;
  int get completedCount => tasks.where((t) => t.isCompleted).length;
  int get overdueCount => tasks.where((t) => t.isOverdue).length;
  int get todayCount {
    final now = DateTime.now();
    return tasks.where((t) {
      if (t.isCompleted || t.dueDate == null) return false;
      return t.dueDate!.year == now.year &&
          t.dueDate!.month == now.month &&
          t.dueDate!.day == now.day;
    }).length;
  }

  double get completionRate => totalCount == 0 ? 0.0 : completedCount / totalCount;

  /// Returns sorted & filtered tasks matching active criteria
  List<TaskModel> get visibleTasks {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    var list = tasks.where((task) {
      // 1. Search Query
      if (searchQuery.isNotEmpty) {
        final query = searchQuery.toLowerCase();
        final matchTitle = task.title.toLowerCase().contains(query);
        final matchDesc = (task.description ?? '').toLowerCase().contains(query);
        final matchTags = task.tags.any((t) => t.name.toLowerCase().contains(query));
        if (!matchTitle && !matchDesc && !matchTags) return false;
      }

      // 2. Project Filter
      if (selectedProjectId != null && task.projectId != selectedProjectId) {
        return false;
      }

      // 3. Priority Filter
      if (selectedPriority != null && task.priority != selectedPriority) {
        return false;
      }

      // 4. Tab Filter
      switch (activeTab) {
        case TaskFilterTab.all:
          return true;
        case TaskFilterTab.today:
          if (task.dueDate == null) return false;
          final d = DateTime(task.dueDate!.year, task.dueDate!.month, task.dueDate!.day);
          return d.isAtSameMomentAs(today);
        case TaskFilterTab.scheduled:
          return !task.isCompleted;
        case TaskFilterTab.completed:
          return task.isCompleted;
        case TaskFilterTab.overdue:
          return task.isOverdue;
      }
    }).toList();

    // Sorting
    list.sort((a, b) {
      // 1. Uncompleted tasks always go to the top (except in completed tab)
      if (activeTab != TaskFilterTab.completed) {
        if (!a.isCompleted && b.isCompleted) return -1;
        if (a.isCompleted && !b.isCompleted) return 1;
      }

      // 2. Always put pinned items first (if not viewing completed)
      if (activeTab != TaskFilterTab.completed) {
        if (a.isPinned && !b.isPinned) return -1;
        if (!a.isPinned && b.isPinned) return 1;
      }

      switch (sortBy) {
        case TaskSortOption.byDeadline:
          if (a.dueDate == null && b.dueDate == null) return 0;
          if (a.dueDate == null) return 1;
          if (b.dueDate == null) return -1;
          return a.dueDate!.compareTo(b.dueDate!);

        case TaskSortOption.byPriority:
          final pMap = {'critical': 0, 'high': 1, 'medium': 2, 'low': 3};
          final pA = pMap[a.priority] ?? 4;
          final pB = pMap[b.priority] ?? 4;
          return pA.compareTo(pB);

        case TaskSortOption.alphabetical:
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());

        case TaskSortOption.newestFirst:
          return b.createdAt.compareTo(a.createdAt);
      }
    });

    return list;
  }

  TaskState copyWith({
    List<TaskModel>? tasks,
    TaskFilterTab? activeTab,
    String? selectedProjectId,
    bool clearProjectFilter = false,
    String? selectedPriority,
    bool clearPriorityFilter = false,
    String? searchQuery,
    TaskSortOption? sortBy,
    TaskModel? lastDeletedTask,
    bool clearLastDeleted = false,
  }) {
    return TaskState(
      tasks: tasks ?? this.tasks,
      activeTab: activeTab ?? this.activeTab,
      selectedProjectId: clearProjectFilter
          ? null
          : (selectedProjectId ?? this.selectedProjectId),
      selectedPriority: clearPriorityFilter
          ? null
          : (selectedPriority ?? this.selectedPriority),
      searchQuery: searchQuery ?? this.searchQuery,
      sortBy: sortBy ?? this.sortBy,
      lastDeletedTask: clearLastDeleted
          ? null
          : (lastDeletedTask ?? this.lastDeletedTask),
    );
  }
}

class TaskCubit extends Cubit<TaskState> {
  static const _uuid = Uuid();
  final ITaskRepository? _repository;
  final ISyncManager? _syncManager;
  String _userId;
  StreamSubscription<List<TaskModel>>? _tasksSubscription;

  TaskCubit({
    ITaskRepository? repository,
    ISyncManager? syncManager,
    String userId = 'u-andrii',
  })  : _repository = repository,
        _syncManager = syncManager,
        _userId = userId,
        super(TaskState(tasks: MockData.getInitialTasks())) {
    if (_repository != null) {
      _listenToRepository();
    }
  }

  void _listenToRepository() {
    _tasksSubscription?.cancel();
    _tasksSubscription = _repository!.watchTasks(_userId).listen(
      (loadedTasks) {
        if (!isClosed) {
          emit(state.copyWith(tasks: loadedTasks));
        }
      },
      onError: (_) {
        // Keep in-memory tasks on stream error
      },
    );
  }

  String get userId => _userId;

  void _syncWithCloudIfNeeded() {
    if (_syncManager != null && _userId.isNotEmpty && !_userId.startsWith('guest-')) {
      _syncManager!.syncPendingQueue(_userId);
    }
  }

  Future<void> syncWithCloud() async {
    if (_syncManager != null && _userId.isNotEmpty && !_userId.startsWith('guest-')) {
      await _syncManager!.syncPendingQueue(_userId);
    }
  }

  /// Switch the active user session (e.g. on login or logout).
  /// If [migratePreviousData] is true, moves all tasks from the previous user to [newUserId] and marks pending sync.
  /// If [clearPreviousData] is true, deletes all local records for the previous user from the device.
  Future<void> switchUser(
    String? newUserId, {
    bool clearPreviousData = false,
    bool migratePreviousData = false,
  }) async {
    final oldUserId = _userId;
    final targetId = (newUserId != null && newUserId.isNotEmpty) ? newUserId : 'guest-1';
    if (oldUserId == targetId) return;

    _tasksSubscription?.cancel();
    _userId = targetId;

    if (migratePreviousData && _repository != null) {
      await _repository!.migrateUserData(
        fromUserId: oldUserId,
        toUserId: targetId,
      );
    } else if (clearPreviousData) {
      if (_repository != null) {
        await _repository!.clearUserData(oldUserId);
      }
      emit(state.copyWith(tasks: []));
    }

    if (_repository != null) {
      _listenToRepository();
    } else {
      if (targetId == 'guest-1') {
        emit(state.copyWith(tasks: []));
      } else {
        emit(state.copyWith(tasks: MockData.getInitialTasks()));
      }
    }

    _syncWithCloudIfNeeded();
    if (_syncManager != null) {
      if (!targetId.startsWith('guest-')) {
        _syncManager!.subscribeToCloudUpdates(targetId);
      } else {
        _syncManager!.unsubscribeFromCloudUpdates();
      }
    }
  }

  void _saveToRepo(TaskModel task) {
    final repo = _repository;
    if (repo is TaskRepository) {
      repo.saveTask(task, userId: _userId);
    } else {
      repo?.saveTask(task);
    }
    _syncWithCloudIfNeeded();
  }

  void _updateInRepo(TaskModel task) {
    final repo = _repository;
    if (repo is TaskRepository) {
      repo.updateTask(task, userId: _userId);
    } else {
      repo?.updateTask(task);
    }
    _syncWithCloudIfNeeded();
  }

  void _deleteFromRepo(String taskId) {
    final repo = _repository;
    if (repo is TaskRepository) {
      repo.deleteTask(taskId, userId: _userId);
    } else {
      repo?.deleteTask(taskId);
    }
    _syncWithCloudIfNeeded();
  }

  @override
  Future<void> close() {
    _tasksSubscription?.cancel();
    return super.close();
  }

  /// Optimistic toggle completion for immediate UI feedback (< 50 ms)
  void toggleTaskCompletion(String taskId) {
    TaskModel? target;
    final updatedList = state.tasks.map((task) {
      if (task.id == taskId) {
        final newStatus = task.isCompleted ? 'todo' : 'completed';
        final newCompletedAt = task.isCompleted ? null : DateTime.now();

        // Also update subtasks if completing main task
        final updatedSubtasks = task.isCompleted
            ? task.subtasks
            : task.subtasks.map((s) => s.copyWith(isCompleted: true)).toList();

        final updated = task.copyWith(
          status: newStatus,
          completedAt: newCompletedAt,
          clearCompletedAt: task.isCompleted,
          subtasks: updatedSubtasks,
          syncStatus: 'pending',
          updatedAt: DateTime.now(),
        );
        target = updated;
        return updated;
      }
      return task;
    }).toList();

    emit(state.copyWith(tasks: updatedList));

    final targetTask = target;
    if (targetTask != null) {
      _updateInRepo(targetTask);
    }
  }

  /// Toggle pin
  void togglePinTask(String taskId) {
    TaskModel? target;
    final updatedList = state.tasks.map((task) {
      if (task.id == taskId) {
        final updated = task.copyWith(
          isPinned: !task.isPinned,
          syncStatus: 'pending',
          updatedAt: DateTime.now(),
        );
        target = updated;
        return updated;
      }
      return task;
    }).toList();

    emit(state.copyWith(tasks: updatedList));

    final targetTask = target;
    if (targetTask != null) {
      _updateInRepo(targetTask);
    }
  }

  /// Toggle subtask completion
  void toggleSubtaskCompletion(String taskId, String subtaskId) {
    TaskModel? target;
    final updatedList = state.tasks.map((task) {
      if (task.id == taskId) {
        final updatedSubtasks = task.subtasks.map((sub) {
          if (sub.id == subtaskId) {
            return sub.copyWith(isCompleted: !sub.isCompleted);
          }
          return sub;
        }).toList();

        // If all subtasks completed, auto-complete parent task
        final allCompleted = updatedSubtasks.isNotEmpty &&
            updatedSubtasks.every((s) => s.isCompleted);

        final updated = task.copyWith(
          subtasks: updatedSubtasks,
          status: allCompleted ? 'completed' : (task.isCompleted ? 'in_progress' : task.status),
          completedAt: allCompleted ? DateTime.now() : (task.isCompleted ? null : task.completedAt),
          clearCompletedAt: !allCompleted && task.isCompleted,
          syncStatus: 'pending',
          updatedAt: DateTime.now(),
        );
        target = updated;
        return updated;
      }
      return task;
    }).toList();

    emit(state.copyWith(tasks: updatedList));

    final targetTask = target;
    if (targetTask != null) {
      _updateInRepo(targetTask);
    }
  }

  /// Reschedule deadline (e.g. from swipe menu)
  void rescheduleTask(String taskId, DateTime? newDeadline) {
    TaskModel? target;
    final updatedList = state.tasks.map((task) {
      if (task.id == taskId) {
        final updated = task.copyWith(
          dueDate: newDeadline,
          clearDueDate: newDeadline == null,
          syncStatus: 'pending',
          updatedAt: DateTime.now(),
        );
        target = updated;
        return updated;
      }
      return task;
    }).toList();

    emit(state.copyWith(tasks: updatedList));

    final targetTask = target;
    if (targetTask != null) {
      _updateInRepo(targetTask);
    }
  }

  /// Delete task with undo capability
  void deleteTask(String taskId) {
    TaskModel? target;
    try {
      target = state.tasks.firstWhere((t) => t.id == taskId);
    } catch (_) {}

    final updated = state.tasks.where((t) => t.id != taskId).toList();
    emit(state.copyWith(
      tasks: updated,
      lastDeletedTask: target,
    ));

    _deleteFromRepo(taskId);
  }

  /// Undo last deletion
  void undoDelete() {
    final target = state.lastDeletedTask;
    if (target != null) {
      final updated = List<TaskModel>.from(state.tasks)..add(target);
      emit(state.copyWith(
        tasks: updated,
        clearLastDeleted: true,
      ));

      _saveToRepo(target);
    }
  }

  /// Create new task or save edited task
  void saveTask(TaskModel task) {
    final existingIndex = state.tasks.indexWhere((t) => t.id == task.id);
    List<TaskModel> updated;
    TaskModel savedTask;

    if (existingIndex >= 0) {
      savedTask = task.copyWith(
        updatedAt: DateTime.now(),
        syncStatus: 'pending',
      );
      updated = List<TaskModel>.from(state.tasks);
      updated[existingIndex] = savedTask;
      _updateInRepo(savedTask);
    } else {
      savedTask = task.id.isEmpty
          ? task.copyWith(
              id: _uuid.v4(),
              createdAt: DateTime.now(),
              updatedAt: DateTime.now(),
              syncStatus: 'pending',
            )
          : task.copyWith(
              updatedAt: DateTime.now(),
              syncStatus: 'pending',
            );
      updated = List<TaskModel>.from(state.tasks)..insert(0, savedTask);
      _saveToRepo(savedTask);
    }

    emit(state.copyWith(tasks: updated));
  }

  void setFilterTab(TaskFilterTab tab) {
    emit(state.copyWith(activeTab: tab));
  }

  void setSearchQuery(String query) {
    emit(state.copyWith(searchQuery: query));
  }

  void setSortOption(TaskSortOption sort) {
    emit(state.copyWith(sortBy: sort));
  }

  void setPriorityFilter(String? priority) {
    if (priority == null || state.selectedPriority == priority) {
      emit(state.copyWith(clearPriorityFilter: true));
    } else {
      emit(state.copyWith(selectedPriority: priority));
    }
  }

  void setProjectFilter(String? projectId) {
    if (projectId == null || state.selectedProjectId == projectId) {
      emit(state.copyWith(clearProjectFilter: true));
    } else {
      emit(state.copyWith(selectedProjectId: projectId));
    }
  }

  /// Unassigns a deleted project from tasks that belonged to it
  void unassignProjectFromTasks(String projectId) {
    if (state.selectedProjectId == projectId) {
      setProjectFilter(null);
    }
    final affected = state.tasks.where((t) => t.projectId == projectId).toList();
    if (affected.isEmpty) return;

    final updatedList = state.tasks.map((task) {
      if (task.projectId == projectId) {
        final updated = task.copyWith(
          clearProject: true,
          syncStatus: 'pending',
          updatedAt: DateTime.now(),
        );
        _updateInRepo(updated);
        return updated;
      }
      return task;
    }).toList();

    emit(state.copyWith(tasks: updatedList));
  }

  /// Unassigns all projects from tasks when all projects are deleted
  void unassignAllProjectsFromTasks() {
    setProjectFilter(null);
    final affected = state.tasks.where((t) => t.projectId != null).toList();
    if (affected.isEmpty) return;

    final updatedList = state.tasks.map((task) {
      if (task.projectId != null) {
        final updated = task.copyWith(
          clearProject: true,
          syncStatus: 'pending',
          updatedAt: DateTime.now(),
        );
        _updateInRepo(updated);
        return updated;
      }
      return task;
    }).toList();

    emit(state.copyWith(tasks: updatedList));
  }
}
