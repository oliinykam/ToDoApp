import '../models/task_model.dart';

/// Базовий інтерфейс для патерна Strategy (Сортування завдань).
///
/// Дозволяє взаємозамінно використовувати різні алгоритми впорядкування
/// без зміни клієнтського коду (TaskCubit / UI).
abstract class TaskSortStrategy {
  String get name;
  List<TaskModel> sort(List<TaskModel> tasks);
}

/// Контекст (Context) патерна Strategy.
/// Зберігає посилання на конкретну стратегію та делегує їй виконання алгоритму.
class TaskSorter {
  TaskSortStrategy _strategy;

  TaskSorter([TaskSortStrategy? strategy])
      : _strategy = strategy ?? const DeadlineSortStrategy();

  void setStrategy(TaskSortStrategy strategy) {
    _strategy = strategy;
  }

  TaskSortStrategy get strategy => _strategy;

  List<TaskModel> sort(List<TaskModel> tasks) {
    return _strategy.sort(tasks);
  }
}

/// Конкретна стратегія: Сортування за терміном виконання (від найближчих).
/// Завдання без дедлайну розміщуються наприкінці списку.
class DeadlineSortStrategy implements TaskSortStrategy {
  const DeadlineSortStrategy();

  @override
  String get name => 'За терміном виконання';

  @override
  List<TaskModel> sort(List<TaskModel> tasks) {
    final list = List<TaskModel>.from(tasks);
    list.sort((a, b) {
      if (a.dueDate == null && b.dueDate == null) return 0;
      if (a.dueDate == null) return 1;
      if (b.dueDate == null) return -1;
      return a.dueDate!.compareTo(b.dueDate!);
    });
    return list;
  }
}

/// Конкретна стратегія: Сортування за рівнем пріоритету (Critical -> High -> Medium -> Low).
class PrioritySortStrategy implements TaskSortStrategy {
  const PrioritySortStrategy();

  @override
  String get name => 'За рівнем важливості';

  static const _priorityRank = {
    'critical': 0,
    'high': 1,
    'medium': 2,
    'low': 3,
  };

  @override
  List<TaskModel> sort(List<TaskModel> tasks) {
    final list = List<TaskModel>.from(tasks);
    list.sort((a, b) {
      final pA = _priorityRank[a.priority] ?? 4;
      final pB = _priorityRank[b.priority] ?? 4;
      return pA.compareTo(pB);
    });
    return list;
  }
}

/// Конкретна стратегія: Сортування за алфавітом (А-Я).
class AlphabeticalSortStrategy implements TaskSortStrategy {
  const AlphabeticalSortStrategy();

  @override
  String get name => 'За алфавітом';

  @override
  List<TaskModel> sort(List<TaskModel> tasks) {
    final list = List<TaskModel>.from(tasks);
    list.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    return list;
  }
}

/// Конкретна стратегія: Сортування за часом додавання (спочатку найновіші).
class NewestFirstSortStrategy implements TaskSortStrategy {
  const NewestFirstSortStrategy();

  @override
  String get name => 'За часом додавання';

  @override
  List<TaskModel> sort(List<TaskModel> tasks) {
    final list = List<TaskModel>.from(tasks);
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }
}

/// Конкретна стратегія: Розумне комплексне сортування (Smart Sort).
/// Пріоритет: Закріплені -> Протерміновані -> Важливість -> Найближчий дедлайн.
class SmartTaskSortStrategy implements TaskSortStrategy {
  const SmartTaskSortStrategy();

  @override
  String get name => 'Розумне сортування (Smart Sort)';

  @override
  List<TaskModel> sort(List<TaskModel> tasks) {
    final now = DateTime.now();
    final list = List<TaskModel>.from(tasks);

    list.sort((a, b) {
      // 1. Закріплені завдання на самому верху
      if (a.isPinned && !b.isPinned) return -1;
      if (!a.isPinned && b.isPinned) return 1;

      // 2. Протерміновані невиконані завдання вище звичайних
      final aOverdue = a.dueDate != null && a.dueDate!.isBefore(now) && !a.isCompleted;
      final bOverdue = b.dueDate != null && b.dueDate!.isBefore(now) && !b.isCompleted;
      if (aOverdue && !bOverdue) return -1;
      if (!aOverdue && bOverdue) return 1;

      // 3. За спаданням пріоритету
      const pRank = {'critical': 0, 'high': 1, 'medium': 2, 'low': 3};
      final pA = pRank[a.priority] ?? 4;
      final pB = pRank[b.priority] ?? 4;
      final pCmp = pA.compareTo(pB);
      if (pCmp != 0) return pCmp;

      // 4. За найближчим дедлайном
      if (a.dueDate != null && b.dueDate != null) {
        final dCmp = a.dueDate!.compareTo(b.dueDate!);
        if (dCmp != 0) return dCmp;
      } else if (a.dueDate != null) {
        return -1;
      } else if (b.dueDate != null) {
        return 1;
      }

      // 5. За часом створення
      return b.createdAt.compareTo(a.createdAt);
    });

    return list;
  }
}

