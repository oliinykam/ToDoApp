import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prof_prac_todo/core/theme/app_colors.dart';
import 'package:prof_prac_todo/core/theme/app_theme.dart';
import 'package:prof_prac_todo/domain/models/task_model.dart';
import 'package:prof_prac_todo/domain/repositories/i_auth_repository.dart';
import 'package:prof_prac_todo/domain/repositories/i_sync_notification.dart';
import 'package:prof_prac_todo/main.dart';
import 'package:prof_prac_todo/presentation/blocs/auth/auth_cubit.dart';
import 'package:prof_prac_todo/presentation/blocs/project/project_cubit.dart';
import 'package:prof_prac_todo/presentation/blocs/task/task_cubit.dart';
import 'package:prof_prac_todo/presentation/blocs/theme/theme_cubit.dart';
import 'package:prof_prac_todo/presentation/screens/profile/profile_screen.dart';
import 'package:prof_prac_todo/presentation/widgets/auth/auth_modal_sheet.dart';

class _FakeSecureStorage extends FlutterSecureStorage {
  final Map<String, String> _store = {};

  @override
  Future<String?> read({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      _store[key];

  @override
  Future<void> write({
    required String key,
    required String? value,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value == null) {
      _store.remove(key);
    } else {
      _store[key] = value;
    }
  }
}

class _FakeSyncManager implements ISyncManager {
  int syncCalls = 0;
  int scheduledCalls = 0;

  @override
  Future<void> syncPendingQueue(String userId) async {
    syncCalls++;
  }

  @override
  void scheduleSync(String userId, {bool projectsDirty = false}) {
    scheduledCalls++;
  }

  @override
  Future<void> Function() subscribeToCloudUpdates(String userId) => () async {};

  @override
  void unsubscribeFromCloudUpdates() {}

  @override
  void handleNetworkChange({required bool isOnline, required String userId}) {}
}

class _FakeAuthRepository implements IAuthRepository {
  @override
  String? currentUserId;
  @override
  bool isGuest;

  _FakeAuthRepository({this.currentUserId = 'u1', this.isGuest = false});

  @override
  bool get isAuthenticated => currentUserId != null;

  @override
  String? get currentUserEmail => isGuest ? null : 'user@example.com';

  @override
  String? get currentUserDisplayName => isGuest ? null : 'Тест Користувач';

  @override
  Stream<String?> get authStateChanges => const Stream.empty();

  @override
  Future<void> signUp({required String email, required String password, String? fullName}) async {}

  @override
  Future<void> signIn({required String email, required String password}) async {}

  @override
  Future<void> signInWithGoogle() async {}

  @override
  Future<void> signInAnonymously() async {}

  @override
  Future<void> linkAnonymousWithEmail({required String email, required String password}) async {}

  @override
  Future<void> sendPasswordResetEmail(String email) async {}

  @override
  Future<void> signOut() async {}
}

Widget _buildTestableProfile({
  required AuthCubit authCubit,
  required TaskCubit taskCubit,
  required ThemeCubit themeCubit,
}) {
  return MultiBlocProvider(
    providers: [
      BlocProvider<AuthCubit>.value(value: authCubit),
      BlocProvider<TaskCubit>.value(value: taskCubit),
      BlocProvider<ProjectCubit>(create: (_) => ProjectCubit()),
      BlocProvider<ThemeCubit>.value(value: themeCubit),
    ],
    child: BlocBuilder<ThemeCubit, ThemeMode>(
      builder: (context, mode) => MaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: mode,
        home: const ProfileScreen(),
      ),
    ),
  );
}

void main() {
  group('ProfileScreen Dynamic Sync Status & Theme Switching Tests', () {
    testWidgets('Shows synced cloud status when authenticated with no pending tasks and triggers manual sync on tap',
        (tester) async {
      final syncManager = _FakeSyncManager();
      final authCubit = AuthCubit(authRepository: _FakeAuthRepository(currentUserId: 'u1', isGuest: false));
      final taskCubit = TaskCubit(syncManager: syncManager, userId: 'u1');
      final themeCubit = ThemeCubit(storage: _FakeSecureStorage());

      await tester.pumpWidget(_buildTestableProfile(
        authCubit: authCubit,
        taskCubit: taskCubit,
        themeCubit: themeCubit,
      ));
      await tester.pumpAndSettle();

      expect(find.text('Хмара'), findsOneWidget);
      expect(find.text('Хмарний акаунт'), findsNothing);
      expect(find.text('Хмарна синхронізація'), findsOneWidget);
      expect(find.text('Синхронізовано з Cloud Firestore (Offline-First)'), findsOneWidget);
      expect(find.byIcon(Icons.cloud_done_outlined), findsOneWidget);

      await tester.ensureVisible(find.text('Хмарна синхронізація'));
      await tester.tap(find.text('Хмарна синхронізація'));
      await tester.pumpAndSettle();

      expect(syncManager.syncCalls, 1);

      await authCubit.close();
      await taskCubit.close();
      await themeCubit.close();
    });

    testWidgets('Shows pending changes count when authenticated with pending tasks', (tester) async {
      final syncManager = _FakeSyncManager();
      final authCubit = AuthCubit(authRepository: _FakeAuthRepository(currentUserId: 'u1', isGuest: false));
      final taskCubit = TaskCubit(syncManager: syncManager, userId: 'u1');
      final themeCubit = ThemeCubit(storage: _FakeSecureStorage());

      taskCubit.saveTask(TaskModel(id: 'p-1', title: 'Pending 1'));
      taskCubit.saveTask(TaskModel(id: 'p-2', title: 'Pending 2'));
      syncManager.syncCalls = 0;

      await tester.pumpWidget(_buildTestableProfile(
        authCubit: authCubit,
        taskCubit: taskCubit,
        themeCubit: themeCubit,
      ));
      await tester.pumpAndSettle();

      expect(find.text('Хмара'), findsOneWidget);
      expect(find.text('Хмарний акаунт'), findsNothing);
      expect(find.text('Хмарна синхронізація'), findsOneWidget);
      expect(find.text('Очікує відправки в хмару (2 змін)'), findsOneWidget);
      expect(find.byIcon(Icons.cloud_sync_outlined), findsOneWidget);

      await tester.ensureVisible(find.text('Хмарна синхронізація'));
      await tester.tap(find.text('Хмарна синхронізація'));
      await tester.pumpAndSettle();

      expect(syncManager.syncCalls, 1);

      await authCubit.close();
      await taskCubit.close();
      await themeCubit.close();
    });

    testWidgets('Shows offline local mode for guest and opens AuthModalSheet on tap', (tester) async {
      final authCubit = AuthCubit(authRepository: _FakeAuthRepository(currentUserId: 'guest-1', isGuest: true));
      final taskCubit = TaskCubit(userId: 'guest-1');
      final themeCubit = ThemeCubit(storage: _FakeSecureStorage());

      await tester.pumpWidget(_buildTestableProfile(
        authCubit: authCubit,
        taskCubit: taskCubit,
        themeCubit: themeCubit,
      ));
      await tester.pumpAndSettle();

      expect(find.text('Офлайн'), findsOneWidget);
      expect(find.text('Офлайн сеанс'), findsNothing);
      expect(find.text('Локальний режим (Офлайн)'), findsOneWidget);
      expect(find.text('Дані зберігаються лише на цьому пристрої'), findsOneWidget);
      expect(find.byIcon(Icons.cloud_off_outlined), findsOneWidget);

      await tester.ensureVisible(find.text('Локальний режим (Офлайн)'));
      await tester.tap(find.text('Локальний режим (Офлайн)'));
      await tester.pumpAndSettle();

      expect(find.byType(AuthModalSheet), findsOneWidget);

      await authCubit.close();
      await taskCubit.close();
      await themeCubit.close();
    });

    testWidgets('Theme picker switches between Light, Dark, and System modes and applies Dark Theme',
        (tester) async {
      final authCubit = AuthCubit();
      final taskCubit = TaskCubit();
      final themeCubit = ThemeCubit(storage: _FakeSecureStorage());

      await tester.pumpWidget(_buildTestableProfile(
        authCubit: authCubit,
        taskCubit: taskCubit,
        themeCubit: themeCubit,
      ));
      await tester.pumpAndSettle();

      expect(find.text('Світла (Material 3)'), findsOneWidget);
      expect(find.byIcon(Icons.wb_sunny_outlined), findsOneWidget);

      // Open theme picker and select Dark
      await tester.ensureVisible(find.text('Тема застосунку'));
      await tester.tap(find.text('Тема застосунку'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Темна (Material 3)'));
      await tester.pumpAndSettle();

      expect(themeCubit.state, ThemeMode.dark);
      expect(find.text('Темна (Material 3)'), findsOneWidget);
      expect(find.byIcon(Icons.dark_mode_outlined), findsOneWidget);

      final scaffoldContext = tester.element(find.byType(Scaffold));
      expect(Theme.of(scaffoldContext).brightness, Brightness.dark);
      expect(Theme.of(scaffoldContext).scaffoldBackgroundColor, AppColors.darkBackground);

      // Switch to System
      await tester.tap(find.text('Тема застосунку'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Системна (Material 3)'));
      await tester.pumpAndSettle();

      expect(themeCubit.state, ThemeMode.system);
      expect(find.text('Системна (Material 3)'), findsOneWidget);

      await authCubit.close();
      await taskCubit.close();
      await themeCubit.close();
    });

    testWidgets('ProfPracTodoApp wires ThemeCubit and applies AppTheme.darkTheme', (tester) async {
      final themeCubit = ThemeCubit(storage: _FakeSecureStorage());

      await tester.pumpWidget(ProfPracTodoApp(themeCubit: themeCubit));
      await tester.pumpAndSettle(const Duration(seconds: 1));

      var app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.themeMode, ThemeMode.light);

      await themeCubit.setThemeMode(ThemeMode.dark);
      await tester.pumpAndSettle(const Duration(seconds: 1));

      app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.title, 'To-Do Planner');
      expect(app.title, isNot(contains('Варіант')));
      expect(app.themeMode, ThemeMode.dark);
      expect(app.darkTheme?.brightness, Brightness.dark);

      await themeCubit.close();
    });

    testWidgets('About tile aligns with settings tiles and omits variant label', (tester) async {
      final authCubit = AuthCubit();
      final taskCubit = TaskCubit();
      final themeCubit = ThemeCubit(storage: _FakeSecureStorage());

      await tester.pumpWidget(_buildTestableProfile(
        authCubit: authCubit,
        taskCubit: taskCubit,
        themeCubit: themeCubit,
      ));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('about_app_icon')), findsOneWidget);
      expect(find.text('To-Do App, v1.0.0'), findsOneWidget);
      expect(find.textContaining('Варіант'), findsNothing);

      final themeTitleLeft = tester.getTopLeft(find.text('Тема застосунку')).dx;
      final aboutTitleLeft = tester.getTopLeft(find.text('Про застосунок')).dx;
      expect((aboutTitleLeft - themeTitleLeft).abs(), lessThanOrEqualTo(1.0));

      await authCubit.close();
      await taskCubit.close();
      await themeCubit.close();
    });
  });
}
