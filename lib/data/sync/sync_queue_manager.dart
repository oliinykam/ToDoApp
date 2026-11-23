import 'dart:async';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../domain/models/subtask_model.dart';
import '../../domain/models/tag_model.dart';
import '../../domain/models/task_model.dart';
import '../../domain/repositories/i_sync_notification.dart';
import '../../domain/repositories/i_task_repository.dart';
import '../../domain/usecases/conflict_resolver.dart';
import '../local/dao/project_tag_dao.dart';
import '../local/dao/task_dao.dart';
import 'network_monitor.dart';

enum SyncStatus { idle, syncing, success, error }

class SyncState {
  final SyncStatus status;
  final int pendingCount;
  final DateTime? lastSyncTime;
  final String? errorMessage;

  const SyncState({
    this.status = SyncStatus.idle,
    this.pendingCount = 0,
    this.lastSyncTime,
    this.errorMessage,
  });

  SyncState copyWith({
    SyncStatus? status,
    int? pendingCount,
    DateTime? lastSyncTime,
    String? errorMessage,
    bool clearError = false,
  }) {
    return SyncState(
      status: status ?? this.status,
      pendingCount: pendingCount ?? this.pendingCount,
      lastSyncTime: lastSyncTime ?? this.lastSyncTime,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Offline-first SyncQueueManager implementing [ISyncManager].
///
/// Features:
/// - Flushes all pending SQLite task and project mutations to Firestore `users/{uid}/...`.
/// - Automatic retry with exponential backoff (1s -> 2s -> 4s -> max 60s).
/// - Conflict resolution using [ConflictResolver] (Last-Write-Wins UTC strategy).
/// - Subscribes to Firestore real-time snapshots to keep SQLite in sync with other devices.
/// - Connects to [NetworkMonitor] to auto-flush whenever connectivity is restored.
class SyncQueueManager implements ISyncManager {
  final ITaskRepository _taskRepository;
  final TaskDao _taskDao;
  final ProjectDao _projectDao;
  final FirebaseFirestore? _firestore;
  final NetworkMonitor? _networkMonitor;
  final Duration _syncDebounceDuration;
  String? _currentUserId;

  final StreamController<SyncState> _syncStateController =
      StreamController<SyncState>.broadcast();
  final StreamController<void> _projectsUpdateController =
      StreamController<void>.broadcast();
  SyncState _currentState = const SyncState();

  StreamSubscription<bool>? _networkSubscription;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _firestoreSubscription;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _firestoreProjectsSubscription;
  Timer? _debounceTimer;
  bool _isSyncing = false;
  bool _needsResync = false;
  String? _pendingResyncUserId;
  bool _projectsDirty = true;

  SyncQueueManager({
    required ITaskRepository taskRepository,
    TaskDao? taskDao,
    ProjectDao? projectDao,
    FirebaseFirestore? firestore,
    NetworkMonitor? networkMonitor,
    Duration syncDebounceDuration = const Duration(seconds: 2),
    String? initialUserId,
  })  : _taskRepository = taskRepository,
        _taskDao = taskDao ?? TaskDao(),
        _projectDao = projectDao ?? ProjectDao(),
        _firestore = firestore,
        _networkMonitor = networkMonitor,
        _syncDebounceDuration = syncDebounceDuration,
        _currentUserId = initialUserId {
    _initNetworkMonitoring();
  }

  Stream<SyncState> get syncStateStream => _syncStateController.stream;
  Stream<void> get onProjectsUpdated => _projectsUpdateController.stream;
  SyncState get currentState => _currentState;
  String? get currentUserId => _currentUserId;
  bool get hasPendingScheduledSync => _debounceTimer?.isActive ?? false;

  void _emit(SyncState state) {
    _currentState = state;
    if (!_syncStateController.isClosed) {
      _syncStateController.add(state);
    }
  }

  void _initNetworkMonitoring() {
    if (_networkMonitor != null) {
      _networkSubscription = _networkMonitor.onConnectivityChanged.listen((isOnline) {
        final uid = _currentUserId;
        if (uid != null && uid.isNotEmpty && !uid.startsWith('guest-')) {
          handleNetworkChange(isOnline: isOnline, userId: uid);
        }
      });
    }
  }

  @override
  void handleNetworkChange({required bool isOnline, required String userId}) {
    if (isOnline) {
      // Restore connection -> trigger background sync
      syncPendingQueue(userId);
    }
  }

  @override
  void scheduleSync(String userId, {bool projectsDirty = false}) {
    if (userId.isEmpty || userId.startsWith('guest-')) return;
    _currentUserId = userId;
    if (projectsDirty) {
      _projectsDirty = true;
    }
    _debounceTimer?.cancel();
    _debounceTimer = Timer(_syncDebounceDuration, () {
      _debounceTimer = null;
      syncPendingQueue(userId);
    });
  }

  @override
  Future<void> syncPendingQueue(String userId, {bool forceProjectsSync = false}) async {
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _currentUserId = userId;
    if (forceProjectsSync) {
      _projectsDirty = true;
    }
    if (_isSyncing) {
      _needsResync = true;
      _pendingResyncUserId = userId;
      return;
    }
    _isSyncing = true;

    _emit(_currentState.copyWith(status: SyncStatus.syncing, clearError: true));

    var attempt = 0;
    const maxAttempts = 4;
    var success = false;
    String? lastError;

    while (attempt < maxAttempts && !success) {
      try {
        final pendingTasks = await _taskRepository.getPendingMutations(userId);

        final firestore = _getFirestore();
        if (firestore == null) {
          // Firestore not available/configured in this environment
          _emit(_currentState.copyWith(pendingCount: pendingTasks.length));
          success = true;
          break;
        }

        List<String> pendingDeletions = [];
        try {
          pendingDeletions = await _taskDao.getPendingDeletions(userId);
        } catch (_) {}

        List<String> pendingProjectDeletions = [];
        try {
          pendingProjectDeletions = await _projectDao.getPendingDeletions(userId);
        } catch (_) {}

        final shouldSyncProjects =
            _projectsDirty || forceProjectsSync || pendingProjectDeletions.isNotEmpty;

        _emit(_currentState.copyWith(
          pendingCount: pendingTasks.length + pendingDeletions.length + pendingProjectDeletions.length,
        ));

        if (pendingTasks.isEmpty &&
            pendingDeletions.isEmpty &&
            pendingProjectDeletions.isEmpty &&
            !shouldSyncProjects) {
          success = true;
          break;
        }

        final userDoc = firestore.collection('users').doc(userId);
        await userDoc.set({
          'last_sync_at': DateTime.now().toUtc().toIso8601String(),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        }, SetOptions(merge: true));

        final userTasksCollection = userDoc.collection('tasks');
        final userProjectsCollection = userDoc.collection('projects');

        // 1. Chunk task mutations & deletions into batches (Firestore batch limit is 500)
        const batchLimit = 400;
        final allDeletions = List<String>.from(pendingDeletions);
        final allTasks = List<TaskModel>.from(pendingTasks);
        var delIdx = 0;
        var taskIdx = 0;

        while (delIdx < allDeletions.length || taskIdx < allTasks.length) {
          final batch = firestore.batch();
          var opCount = 0;

          final batchDeletions = <String>[];
          while (delIdx < allDeletions.length && opCount < batchLimit) {
            final taskId = allDeletions[delIdx++];
            batch.delete(userTasksCollection.doc(taskId));
            batchDeletions.add(taskId);
            opCount++;
          }

          final batchTasks = <TaskModel>[];
          while (taskIdx < allTasks.length && opCount < batchLimit) {
            final task = allTasks[taskIdx++];
            final data = _taskToFirestoreMap(task);
            batch.set(userTasksCollection.doc(task.id), data, SetOptions(merge: true));
            batchTasks.add(task);
            opCount++;
          }

          await batch.commit();

          for (final taskId in batchDeletions) {
            await _taskDao.removePendingDeletion(taskId);
          }

          // Mark tasks synced in SQLite AND notify repository stream subscribers
          await _taskRepository.markTasksSynced(
            batchTasks.map((t) => t.id).toList(),
            userId: userId,
          );
        }

        // 2. Synchronize projects only when dirty or project deletions exist
        if (shouldSyncProjects) {
          final projectBatch = firestore.batch();
          for (final projId in pendingProjectDeletions) {
            projectBatch.delete(userProjectsCollection.doc(projId));
          }

          final localProjects = await _projectDao.getProjectsForUser(userId);
          for (final p in localProjects) {
            final projId = p['project_id'] as String;
            projectBatch.set(userProjectsCollection.doc(projId), {
              'id': projId,
              'name': p['name'],
              'color_hex': p['color_hex'] ?? '#2563EB',
              'icon_name': p['icon_name'] ?? 'folder',
              'is_default': (p['is_default'] as int? ?? 0) == 1,
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            }, SetOptions(merge: true));
          }

          await projectBatch.commit();

          for (final projId in pendingProjectDeletions) {
            await _projectDao.removePendingDeletion(projId);
          }

          _projectsDirty = false;
        }

        success = true;
      } catch (e) {
        attempt++;
        lastError = e.toString();
        debugPrint('[SyncQueueManager] Attempt $attempt failed for user $userId: $e');
        if (attempt < maxAttempts) {
          // Exponential backoff: min(60s, 2^(attempt-1) seconds + jitter)
          final delaySeconds = min(60, pow(2, attempt - 1).toInt());
          await Future<void>.delayed(Duration(seconds: delaySeconds));
        }
      }
    }

    _isSyncing = false;

    final followUpUserId = (_needsResync && success) ? _pendingResyncUserId : null;
    _needsResync = false;
    _pendingResyncUserId = null;

    if (followUpUserId != null) {
      await syncPendingQueue(followUpUserId);
      return;
    }

    if (success) {
      _emit(_currentState.copyWith(
        status: SyncStatus.success,
        pendingCount: 0,
        lastSyncTime: DateTime.now(),
        clearError: true,
      ));
    } else {
      _emit(_currentState.copyWith(
        status: SyncStatus.error,
        errorMessage: lastError,
      ));
    }
  }

  @override
  Future<void> Function() subscribeToCloudUpdates(String userId) {
    _currentUserId = userId;
    _firestoreSubscription?.cancel();
    _firestoreSubscription = null;
    _firestoreProjectsSubscription?.cancel();
    _firestoreProjectsSubscription = null;

    final firestore = _getFirestore();
    if (firestore == null) {
      return () async {};
    }

    final tasksCollection = firestore
        .collection('users')
        .doc(userId)
        .collection('tasks');

    final projectsCollection = firestore
        .collection('users')
        .doc(userId)
        .collection('projects');

    // 1. Subscribe to tasks
    _firestoreSubscription = tasksCollection.snapshots().listen((snapshot) async {
      for (final docChange in snapshot.docChanges) {
        // Skip local mutations that haven't been confirmed by the server yet
        if (docChange.doc.metadata.hasPendingWrites) {
          continue;
        }

        if (docChange.type == DocumentChangeType.added ||
            docChange.type == DocumentChangeType.modified) {
          final data = docChange.doc.data();
          if (data == null) continue;

          final remoteTask = _firestoreMapToTask(data, docId: docChange.doc.id);
          final localTask = await _taskRepository.getTaskById(remoteTask.id);

          if (localTask == null) {
            // Check if this task was deleted locally and is pending deletion
            final isDeleted = await _taskDao.isPendingDeletion(remoteTask.id);
            if (isDeleted) {
              // Task was deleted locally; propagate deletion to Firestore
              try {
                await tasksCollection.doc(remoteTask.id).delete();
                await _taskDao.removePendingDeletion(remoteTask.id);
              } catch (_) {}
              continue;
            }

            // New remote task -> save to SQLite as synced for the active user
            await _taskRepository.saveTask(
              remoteTask.copyWith(syncStatus: 'synced'),
              userId: userId,
            );
          } else {
            // Existing task -> resolve conflict
            final resolved = ConflictResolver.resolve(localTask, remoteTask);

            if (resolved == remoteTask) {
              // Remote won -> update local cache with active userId
              await _taskRepository.updateTask(
                resolved.copyWith(syncStatus: 'synced'),
                userId: userId,
              );
            } else {
              // Local won -> remote is outdated. Re-push if pending
              if (localTask.syncStatus == 'pending') {
                try {
                  await tasksCollection.doc(localTask.id).set(
                    _taskToFirestoreMap(localTask),
                    SetOptions(merge: true),
                  );
                  await _taskDao.updateSyncStatus(localTask.id, 'synced');
                } catch (_) {}
              }
            }
          }
        } else if (docChange.type == DocumentChangeType.removed) {
          // Propagate remote deletion to local SQLite and notify repository subscribers
          await _taskRepository.deleteTask(
            docChange.doc.id,
            userId: userId,
            recordPending: false,
          );
          await _taskDao.removePendingDeletion(docChange.doc.id);
        }
      }
    });

    // 2. Subscribe to projects
    _firestoreProjectsSubscription = projectsCollection.snapshots().listen((snapshot) async {
      var hasChanged = false;
      for (final docChange in snapshot.docChanges) {
        if (docChange.doc.metadata.hasPendingWrites) continue;

        if (docChange.type == DocumentChangeType.added ||
            docChange.type == DocumentChangeType.modified) {
          final data = docChange.doc.data();
          if (data == null) continue;

          final projId = (data['id'] as String?)?.isNotEmpty == true
              ? (data['id'] as String)
              : docChange.doc.id;

          final isDeleted = await _projectDao.isPendingDeletion(projId);
          if (isDeleted) {
            try {
              await projectsCollection.doc(projId).delete();
              await _projectDao.removePendingDeletion(projId);
            } catch (_) {}
            continue;
          }

          await _projectDao.insertProject({
            'project_id': projId,
            'user_id': userId,
            'name': data['name'] as String? ?? 'Проєкт',
            'color_hex': data['color_hex'] as String? ?? '#2563EB',
            'icon_name': data['icon_name'] as String? ?? 'folder',
            'is_default': (data['is_default'] as bool? ?? false) ? 1 : 0,
          });
          hasChanged = true;
        } else if (docChange.type == DocumentChangeType.removed) {
          await _projectDao.deleteProject(docChange.doc.id);
          await _projectDao.removePendingDeletion(docChange.doc.id);
          hasChanged = true;
        }
      }

      if (hasChanged && !_projectsUpdateController.isClosed) {
        _projectsUpdateController.add(null);
      }
    });

    return () async {
      await _firestoreSubscription?.cancel();
      _firestoreSubscription = null;
      await _firestoreProjectsSubscription?.cancel();
      _firestoreProjectsSubscription = null;
    };
  }

  @override
  void unsubscribeFromCloudUpdates() {
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _needsResync = false;
    _pendingResyncUserId = null;
    _firestoreSubscription?.cancel();
    _firestoreSubscription = null;
    _firestoreProjectsSubscription?.cancel();
    _firestoreProjectsSubscription = null;
  }

  FirebaseFirestore? _getFirestore() {
    if (_firestore != null) return _firestore;
    try {
      return FirebaseFirestore.instance;
    } catch (_) {
      // Firebase not initialized in test/mock environment
      return null;
    }
  }

  Map<String, dynamic> _taskToFirestoreMap(TaskModel task) {
    return {
      'id': task.id,
      'title': task.title,
      'description': task.description,
      'priority': task.priority,
      'status': task.status,
      'due_date': task.dueDate?.toUtc().toIso8601String(),
      'completed_at': task.completedAt?.toUtc().toIso8601String(),
      'recurrence_rule': task.recurrenceRule,
      'is_pinned': task.isPinned,
      'project_id': task.projectId,
      'project_name': task.projectName,
      'project_color_hex': task.projectColorHex,
      'tags': task.tags
          .map((t) => {'id': t.id, 'name': t.name, 'color_hex': t.colorHex})
          .toList(),
      'subtasks': task.subtasks
          .map((s) => {
                'id': s.id,
                'title': s.title,
                'is_completed': s.isCompleted,
                'order_index': s.orderIndex,
              })
          .toList(),
      'reminder_interval': task.reminderInterval,
      'created_at': task.createdAt.toUtc().toIso8601String(),
      'updated_at': task.updatedAt.toUtc().toIso8601String(),
    };
  }

  TaskModel _firestoreMapToTask(Map<String, dynamic> map, {String? docId}) {
    final rawTags = (map['tags'] as List<dynamic>?) ?? [];
    final tags = rawTags.map((t) {
      final m = t as Map<String, dynamic>;
      return TagModel(
        id: m['id'] as String? ?? '',
        name: m['name'] as String? ?? '',
        colorHex: m['color_hex'] as String? ?? '#64748B',
      );
    }).toList();

    final rawSubtasks = (map['subtasks'] as List<dynamic>?) ?? [];
    final subtasks = rawSubtasks.map((s) {
      final m = s as Map<String, dynamic>;
      return SubtaskModel(
        id: m['id'] as String? ?? '',
        taskId: (map['id'] as String?) ?? docId ?? '',
        title: m['title'] as String? ?? '',
        isCompleted: m['is_completed'] as bool? ?? false,
        orderIndex: m['order_index'] as int? ?? 0,
      );
    }).toList();

    final id = (map['id'] as String?)?.isNotEmpty == true
        ? (map['id'] as String)
        : (docId ?? '');

    return TaskModel(
      id: id,
      title: map['title'] as String? ?? 'Untitled',
      description: map['description'] as String?,
      priority: map['priority'] as String? ?? 'medium',
      status: map['status'] as String? ?? 'todo',
      dueDate: _parseIso(map['due_date']),
      completedAt: _parseIso(map['completed_at']),
      recurrenceRule: map['recurrence_rule'] as String? ?? 'none',
      isPinned: map['is_pinned'] as bool? ?? false,
      projectId: map['project_id'] as String?,
      projectName: map['project_name'] as String?,
      projectColorHex: map['project_color_hex'] as String?,
      tags: tags,
      subtasks: subtasks,
      reminderInterval: map['reminder_interval'] as String?,
      syncStatus: 'synced',
      createdAt: _parseIso(map['created_at']) ?? DateTime.now(),
      updatedAt: _parseIso(map['updated_at']) ?? DateTime.now(),
    );
  }

  DateTime? _parseIso(dynamic val) {
    if (val == null) return null;
    if (val is Timestamp) return val.toDate();
    if (val is String && val.isNotEmpty) {
      return DateTime.tryParse(val)?.toLocal();
    }
    return null;
  }

  void dispose() {
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _needsResync = false;
    _pendingResyncUserId = null;
    _networkSubscription?.cancel();
    _firestoreSubscription?.cancel();
    _firestoreProjectsSubscription?.cancel();
    _projectsUpdateController.close();
    _syncStateController.close();
  }
}
