import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/theme/app_theme.dart';
import 'data/local/dao/project_tag_dao.dart';
import 'data/notifications/fcm_service.dart';
import 'data/notifications/notification_service.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/task_repository.dart';
import 'data/sync/network_monitor.dart';
import 'data/sync/sync_queue_manager.dart';
import 'domain/observers/task_observer.dart';
import 'presentation/blocs/auth/auth_cubit.dart';
import 'presentation/blocs/project/project_cubit.dart';
import 'presentation/blocs/task/task_cubit.dart';
import 'presentation/blocs/theme/theme_cubit.dart';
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

  // Register GoF TaskObservers for reminders, gamification streaks, and audit logging
  TaskEventPublisher.instance
    ..subscribe(ReminderTaskObserver(notificationService))
    ..subscribe(StreakGamificationObserver())
    ..subscribe(AuditLogObserver());

  // 3. Initialize Repositories & DAOs (SQLite SSOT + Firebase)
  final taskRepository = TaskRepository();
  final projectDao = ProjectDao();
  final authRepository = isFirebaseReady ? AuthRepository() : null;
  final initialUserId = authRepository?.currentUserId ?? 'u-andrii';

  // 4. Start Firebase Cloud Messaging (FCM) if Firebase is available
  if (isFirebaseReady) {
    try {
      final fcmService = FcmService(notificationService: notificationService);
      fcmService.initialise(userId: initialUserId);
    } catch (e) {
      debugPrint('FCM initialization skipped or failed: $e');
    }
  }

  // 5. Start background sync queue if Firebase is active
  SyncQueueManager? syncQueueManager;
  if (isFirebaseReady) {
    try {
      final networkMonitor = NetworkMonitor();
      syncQueueManager = SyncQueueManager(
        taskRepository: taskRepository,
        projectDao: projectDao,
        networkMonitor: networkMonitor,
        initialUserId: initialUserId,
      );
      // Auto-replicate pending SQLite tasks & projects on app launch & subscribe to cloud updates
      if (initialUserId.isNotEmpty && !initialUserId.startsWith('guest-')) {
        syncQueueManager.syncPendingQueue(initialUserId);
        syncQueueManager.subscribeToCloudUpdates(initialUserId);
      }
    } catch (e) {
      debugPrint('SyncQueueManager startup error: $e');
    }
  }

  // 6. Load saved theme preference
  final themeCubit = ThemeCubit();
  await themeCubit.loadTheme();

  runApp(ProfPracTodoApp(
    taskRepository: taskRepository,
    projectDao: projectDao,
    authRepository: authRepository,
    syncQueueManager: syncQueueManager,
    themeCubit: themeCubit,
    initialUserId: initialUserId,
  ));
}

class ProfPracTodoApp extends StatefulWidget {
  final TaskRepository? taskRepository;
  final ProjectDao? projectDao;
  final AuthRepository? authRepository;
  final SyncQueueManager? syncQueueManager;
  final ThemeCubit? themeCubit;
  final String initialUserId;

  const ProfPracTodoApp({
    super.key,
    this.taskRepository,
    this.projectDao,
    this.authRepository,
    this.syncQueueManager,
    this.themeCubit,
    this.initialUserId = 'u-andrii',
  });

  @override
  State<ProfPracTodoApp> createState() => _ProfPracTodoAppState();
}

class _ProfPracTodoAppState extends State<ProfPracTodoApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      final sync = widget.syncQueueManager;
      final uid = sync?.currentUserId;
      if (sync != null &&
          sync.hasPendingScheduledSync &&
          uid != null &&
          uid.isNotEmpty &&
          !uid.startsWith('guest-')) {
        sync.syncPendingQueue(uid);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        if (widget.themeCubit != null)
          BlocProvider<ThemeCubit>.value(value: widget.themeCubit!)
        else
          BlocProvider<ThemeCubit>(create: (_) => ThemeCubit()),
        BlocProvider<AuthCubit>(
          create: (_) => AuthCubit(authRepository: widget.authRepository),
        ),
        BlocProvider<ProjectCubit>(
          create: (_) => ProjectCubit(
            projectDao: widget.projectDao,
            syncManager: widget.syncQueueManager,
            userId: widget.initialUserId,
          ),
        ),
        BlocProvider<TaskCubit>(
          create: (_) => TaskCubit(
            repository: widget.taskRepository,
            syncManager: widget.syncQueueManager,
            userId: widget.initialUserId,
          ),
        ),
      ],
      child: BlocBuilder<ThemeCubit, ThemeMode>(
        builder: (context, themeMode) {
          return MaterialApp(
            title: 'To-Do Planner (Варіант №25)',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: themeMode,
            home: const HomeScreen(),
          );
        },
      ),
    );
  }
}
