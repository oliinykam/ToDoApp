import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:prof_prac_todo/data/local/database/local_database.dart';
import 'package:prof_prac_todo/data/local/dao/task_dao.dart';
import 'package:prof_prac_todo/data/local/dao/subtask_dao.dart';
import 'package:prof_prac_todo/data/local/dao/user_dao.dart';

void main() {
  // Initialize sqflite ffi for desktop/test runner
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Database db;
  late LocalDatabase localDb;
  late TaskDao taskDao;
  late SubtaskDao subtaskDao;
  late UserDao userDao;

  setUp(() async {
    // Open in-memory SQLite database for integration testing
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await LocalDatabase.createSchema(db);
    localDb = LocalDatabase.createForTesting(db);

    taskDao = TaskDao(db: localDb);
    subtaskDao = SubtaskDao(db: localDb);
    userDao = UserDao(db: localDb);

    // Seed test user (satisfies foreign key constraints)
    await userDao.ensureUserExists(
      userId: 'user_test_01',
      email: 'student@pnu.edu.ua',
      fullName: 'Олійник Андрій',
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('Інтеграційні тести взаємодії з SQLite БД (Lab 11 Integration Tests)', () {
    test('IT-001: Додавання завдання до бази даних та його отримання за ID', () async {
      // 1. Arrange & Act
      final taskData = {
        'task_id': 'task-001',
        'user_id': 'user_test_01',
        'title': 'Підготувати звіт до лабораторної 11',
        'description': 'Описати результати Unit та інтеграційних тестів',
        'priority': 'high',
        'status': 'todo',
        'sync_status': 'pending',
        'is_pinned': 1,
      };

      await taskDao.insertTask(taskData);

      // 2. Assert
      final fetched = await taskDao.getTaskById('task-001');
      expect(fetched, isNotNull);
      expect(fetched!['task_id'], 'task-001');
      expect(fetched['title'], 'Підготувати звіт до лабораторної 11');
      expect(fetched['priority'], 'high');
      expect(fetched['status'], 'todo');
      expect(fetched['is_pinned'], 1);
    });

    test('IT-002: Оновлення статусу та полів завдання в базі даних', () async {
      // 1. Arrange
      final initialTask = {
        'task_id': 'task-002',
        'user_id': 'user_test_01',
        'title': 'Завдання для оновлення',
        'priority': 'medium',
        'status': 'todo',
        'sync_status': 'pending',
      };
      await taskDao.insertTask(initialTask);

      // 2. Act
      final updatedTask = {
        'task_id': 'task-002',
        'user_id': 'user_test_01',
        'title': 'Завдання виконане успішно',
        'priority': 'critical',
        'status': 'completed',
        'sync_status': 'synced',
      };
      await taskDao.updateTask(updatedTask);

      // 3. Assert
      final fetched = await taskDao.getTaskById('task-002');
      expect(fetched, isNotNull);
      expect(fetched!['title'], 'Завдання виконане успішно');
      expect(fetched['status'], 'completed');
      expect(fetched['priority'], 'critical');
    });

    test('IT-003: Каскадне видалення завдання разом із пов’язаними підзавданнями', () async {
      // 1. Arrange
      await taskDao.insertTask({
        'task_id': 'task-parent',
        'user_id': 'user_test_01',
        'title': 'Головне завдання з чек-лістом',
        'priority': 'low',
        'status': 'todo',
        'sync_status': 'synced',
      });

      await subtaskDao.insertSubtask({
        'subtask_id': 'subtask-01',
        'task_id': 'task-parent',
        'title': 'Підзавдання 1',
        'is_completed': 0,
        'order_index': 0,
      });

      // Перевіряємо наявність перед видаленням
      final initialSubtasks = await subtaskDao.getSubtasksForTask('task-parent');
      expect(initialSubtasks.length, 1);

      // 2. Act: Hard-delete батьківського завдання
      await taskDao.deleteTask('task-parent', userId: null);

      // 3. Assert: Завдання та залежні підзавдання видалено
      final fetchedTask = await taskDao.getTaskById('task-parent');
      final remainingSubtasks = await subtaskDao.getSubtasksForTask('task-parent');
      expect(fetchedTask, isNull);
      expect(remainingSubtasks.isEmpty, isTrue);
    });

    test('IT-004: Фіксація черги видалень pending_deletions для офлайн-синхронізації', () async {
      // 1. Arrange
      await taskDao.insertTask({
        'task_id': 'task-pending-del',
        'user_id': 'user_test_01',
        'title': 'Завдання на видалення в офлайні',
        'priority': 'low',
        'status': 'todo',
        'sync_status': 'synced',
      });

      // 2. Act: Видалення з вказанням userId фіксує запис у pending_deletions
      await taskDao.deleteTask('task-pending-del', userId: 'user_test_01');

      // 3. Assert
      final isPending = await taskDao.isPendingDeletion('task-pending-del');
      final pendingList = await taskDao.getPendingDeletions('user_test_01');
      expect(isPending, isTrue);
      expect(pendingList.contains('task-pending-del'), isTrue);
    });
  });
}

