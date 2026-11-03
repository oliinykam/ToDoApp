import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/theme/app_theme.dart';
import 'data/notifications/notification_service.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/task_repository.dart';
import 'data/sync/network_monitor.dart';
import 'data/sync/sync_queue_manager.dart';
import 'presentation/blocs/auth/auth_cubit.dart';
import 'presentation/blocs/project/project_cubit.dart';
import 'presentation/blocs/task/task_cubit.dart';
import 'presentation/screens/home/home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Initialize Firebase
  var isFirebaseReady = false;
  try {
    await Firebase.initializeApp();
    isFirebaseReady = true;
    debugPrint('Firebase successfully initialized');
  } catch (e) {
    debugPrint('Firebase initialization skipped or failed: $e');
  }

  // 2. Initialize native push & local notification channels
  final notificationService = NotificationService();
  try {
    await notificationService.initialise();
  } catch (e) {
    debugPrint('Notification service initialization skipped or failed: $e');
  }

  // 3. Initialize Repositories (SQLite SSOT + Firebase)
  final taskRepository = TaskRepository();
  final authRepository = isFirebaseReady ? AuthRepository() : null;
  final initialUserId = authRepository?.currentUserId ?? 'u-andrii';

  // 4. Start background sync queue if Firebase is active
  SyncQueueManager? syncQueueManager;
  if (isFirebaseReady) {
    try {
      final networkMonitor = NetworkMonitor();
      syncQueueManager = SyncQueueManager(
        taskRepository: taskRepository,
        networkMonitor: networkMonitor,
        initialUserId: initialUserId,
      );
      // Auto-replicate pending SQLite tasks on app launch & subscribe to cloud updates
      if (initialUserId.isNotEmpty && !initialUserId.startsWith('guest-')) {
        syncQueueManager.syncPendingQueue(initialUserId);
        syncQueueManager.subscribeToCloudUpdates(initialUserId);
      }
    } catch (e) {
      debugPrint('SyncQueueManager startup error: $e');
    }
  }

  runApp(ProfPracTodoApp(
    taskRepository: taskRepository,
    authRepository: authRepository,
    syncQueueManager: syncQueueManager,
    initialUserId: initialUserId,
  ));
}

class ProfPracTodoApp extends StatelessWidget {
  final TaskRepository? taskRepository;
  final AuthRepository? authRepository;
  final SyncQueueManager? syncQueueManager;
  final String initialUserId;

  const ProfPracTodoApp({
    super.key,
    this.taskRepository,
    this.authRepository,
    this.syncQueueManager,
    this.initialUserId = 'u-andrii',
  });

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthCubit>(
          create: (_) => AuthCubit(authRepository: authRepository),
        ),
        BlocProvider<ProjectCubit>(
          create: (_) => ProjectCubit(),
        ),
        BlocProvider<TaskCubit>(
          create: (_) => TaskCubit(
            repository: taskRepository,
            syncManager: syncQueueManager,
            userId: initialUserId,
          ),
        ),
      ],
      child: MaterialApp(
        title: 'To-Do Planner (Варіант №25)',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        themeMode: ThemeMode.light,
        home: const HomeScreen(),
      ),
    );
  }
}
