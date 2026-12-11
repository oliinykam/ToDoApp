import 'package:flutter_test/flutter_test.dart';
import 'package:prof_prac_todo/domain/models/task_model.dart';
import 'package:prof_prac_todo/domain/strategies/task_sort_strategy.dart';

void main() {
  group('GoF Strategy Pattern Tests (TaskSortStrategy)', () {
    late TaskModel criticalTask;
    late TaskModel lowTask;
    late TaskModel tomorrowTask;
    late TaskModel nextWeekTask;
    late TaskModel noDeadlineTask;

    setUp(() {
      final now = DateTime.now();
      criticalTask = TaskModel(
        id: '1',
        title: 'Б - Критичне завдання',
        priority: 'critical',
        status: 'todo',
        createdAt: now.subtract(const Duration(days: 2)),
        dueDate: now.add(const Duration(days: 3)),
      );

      lowTask = TaskModel(
        id: '2',
        title: 'А - Низьке завдання',
        priority: 'low',
        status: 'todo',
        createdAt: now.subtract(const Duration(days: 5)),
        dueDate: now.add(const Duration(days: 1)),
      );

      tomorrowTask = TaskModel(
        id: '3',
        title: 'В - Завтрашнє завдання',
        priority: 'medium',
        status: 'todo',
        createdAt: now.subtract(const Duration(days: 1)),
        dueDate: now.add(const Duration(days: 1)),
      );

      nextWeekTask = TaskModel(
        id: '4',
        title: 'Г - Завдання наступного тижня',
        priority: 'high',
        status: 'todo',
        createdAt: now,
        dueDate: now.add(const Duration(days: 7)),
      );

      noDeadlineTask = TaskModel(
        id: '5',
        title: 'Д - Без дедлайну',
        priority: 'high',
        status: 'todo',
        createdAt: now.subtract(const Duration(hours: 1)),
        dueDate: null,
      );
    });

    test('DeadlineSortStrategy sorts by dueDate ascending, placing nulls last', () {
      const strategy = DeadlineSortStrategy();
      final tasks = [noDeadlineTask, nextWeekTask, tomorrowTask];
      final sorted = strategy.sort(tasks);

      expect(sorted[0].id, tomorrowTask.id);
      expect(sorted[1].id, nextWeekTask.id);
      expect(sorted[2].id, noDeadlineTask.id);
    });

    test('PrioritySortStrategy sorts critical -> high -> medium -> low', () {
      const strategy = PrioritySortStrategy();
      final tasks = [lowTask, tomorrowTask, nextWeekTask, criticalTask];
      final sorted = strategy.sort(tasks);

      expect(sorted.map((t) => t.priority).toList(), ['critical', 'high', 'medium', 'low']);
    });

    test('AlphabeticalSortStrategy sorts by title A-Z case-insensitively', () {
      const strategy = AlphabeticalSortStrategy();
      final tasks = [criticalTask, lowTask, tomorrowTask]; // 'Б', 'А', 'В'
      final sorted = strategy.sort(tasks);

      expect(sorted[0].title.startsWith('А'), true);
      expect(sorted[1].title.startsWith('Б'), true);
      expect(sorted[2].title.startsWith('В'), true);
    });

    test('NewestFirstSortStrategy sorts by creation date descending', () {
      const strategy = NewestFirstSortStrategy();
      final tasks = [lowTask, criticalTask, nextWeekTask];
      final sorted = strategy.sort(tasks);

      expect(sorted[0].id, nextWeekTask.id); // most recent
      expect(sorted[2].id, lowTask.id); // oldest (5 days ago)
    });

    test('SmartTaskSortStrategy prioritizes pinned and overdue tasks', () {
      const strategy = SmartTaskSortStrategy();
      final now = DateTime.now();

      final pinnedTask = lowTask.copyWith(isPinned: true);
      final overdueTask = tomorrowTask.copyWith(
        dueDate: now.subtract(const Duration(days: 1)),
      );

      final tasks = [criticalTask, pinnedTask, overdueTask];
      final sorted = strategy.sort(tasks);

      expect(sorted[0].id, pinnedTask.id); // Pinned takes top spot
      expect(sorted[1].id, overdueTask.id); // Overdue takes second spot
      expect(sorted[2].id, criticalTask.id);
    });

    test('TaskSorter Context changes strategy dynamically at runtime', () {
      final sorter = TaskSorter(const PrioritySortStrategy());
      final tasks = [lowTask, criticalTask];

      // Strategy 1: Priority
      var sorted = sorter.sort(tasks);
      expect(sorted.first.id, criticalTask.id);

      // Switch Strategy to Alphabetical
      sorter.setStrategy(const AlphabeticalSortStrategy());
      sorted = sorter.sort(tasks);
      expect(sorted.first.id, lowTask.id); // 'А' before 'Б'
    });
  });
}

