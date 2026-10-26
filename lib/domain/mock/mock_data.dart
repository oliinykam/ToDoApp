import '../models/project_model.dart';
import '../models/subtask_model.dart';
import '../models/tag_model.dart';
import '../models/task_model.dart';
import '../models/user_model.dart';

/// Prepopulated realistic sample data for UI demonstration and development.
class MockData {
  MockData._();

  static final UserModel defaultUser = UserModel(
    id: 'u1',
    fullName: 'Андрій Олійник',
    email: 'andrii.oliinyk.23@pnu.edu.ua',
    isAnonymous: false,
    avatarUrl: null,
  );

  static final List<ProjectModel> initialProjects = [
    const ProjectModel(
      id: 'p1',
      name: 'Навчання (ПДС)',
      colorHex: '#7C3AED', // Purple
      iconName: 'school',
      orderIndex: 0,
      isDefault: true,
    ),
    const ProjectModel(
      id: 'p2',
      name: 'Робочі проєкти',
      colorHex: '#2563EB', // Blue
      iconName: 'work',
      orderIndex: 1,
    ),
    const ProjectModel(
      id: 'p3',
      name: 'Особисте та дім',
      colorHex: '#059669', // Green
      iconName: 'home',
      orderIndex: 2,
    ),
    const ProjectModel(
      id: 'p4',
      name: 'Здоровʼя та спорт',
      colorHex: '#EA580C', // Orange
      iconName: 'fitness_center',
      orderIndex: 3,
    ),
  ];

  static final List<TagModel> initialTags = [
    const TagModel(id: 't1', name: 'Дедлайн', colorHex: '#DC2626'),
    const TagModel(id: 't2', name: 'Лабораторна', colorHex: '#7C3AED'),
    const TagModel(id: 't3', name: 'Flutter', colorHex: '#2563EB'),
    const TagModel(id: 't4', name: 'Терміново', colorHex: '#EA580C'),
    const TagModel(id: 't5', name: 'Документи', colorHex: '#059669'),
  ];

  static List<TaskModel> getInitialTasks() {
    final now = DateTime.now();

    return [
      TaskModel(
        id: 'task-1',
        title: 'Підготувати звіт до лабораторної роботи №5',
        description:
            'Оформити результати проєктування бази даних SQLite у 3NF та додати скріншоти виконання аналітичних SQL-запитів.',
        priority: 'critical',
        status: 'in_progress',
        isPinned: true,
        dueDate: DateTime(now.year, now.month, now.day, 18, 0), // Today 18:00
        reminderInterval: '1_hour_before',
        projectId: 'p1',
        projectName: 'Навчання (ПДС)',
        projectColorHex: '#7C3AED',
        tags: [initialTags[0], initialTags[1]],
        subtasks: const [
          SubtaskModel(
            id: 'sub-1-1',
            taskId: 'task-1',
            title: 'Визначити 7 основних сутностей',
            isCompleted: true,
            orderIndex: 0,
          ),
          SubtaskModel(
            id: 'sub-1-2',
            taskId: 'task-1',
            title: 'Побудувати концептуальну та логічну ER-діаграму',
            isCompleted: true,
            orderIndex: 1,
          ),
          SubtaskModel(
            id: 'sub-1-3',
            taskId: 'task-1',
            title: 'Виконати аналітичні запити вибірки завдань та сповіщень',
            isCompleted: false,
            orderIndex: 2,
          ),
          SubtaskModel(
            id: 'sub-1-4',
            taskId: 'task-1',
            title: 'Сформувати висновок та експортувати у PDF',
            isCompleted: false,
            orderIndex: 3,
          ),
        ],
      ),
      TaskModel(
        id: 'task-2',
        title: 'Розробити архітектуру клієнтського інтерфейсу To-Do',
        description:
            'Спроєктувати дизайн-систему Material 3: кольори, типографіку та атомарні віджети для списку завдань.',
        priority: 'high',
        status: 'todo',
        isPinned: true,
        dueDate: DateTime(now.year, now.month, now.day + 1, 14, 0), // Tomorrow 14:00
        reminderInterval: '15_min_before',
        projectId: 'p2',
        projectName: 'Робочі проєкти',
        projectColorHex: '#2563EB',
        tags: [initialTags[2], initialTags[3]],
        subtasks: const [
          SubtaskModel(
            id: 'sub-2-1',
            taskId: 'task-2',
            title: 'Створити карту кольорів пріоритетів',
            isCompleted: true,
            orderIndex: 0,
          ),
          SubtaskModel(
            id: 'sub-2-2',
            taskId: 'task-2',
            title: 'Налаштувати світлу тему Material 3',
            isCompleted: false,
            orderIndex: 1,
          ),
        ],
      ),
      TaskModel(
        id: 'task-3',
        title: 'Узгодити специфікацію ASR вимог',
        description:
            'Перевірити відповідність матриці архітектурно значущих вимог (FR-01 до FR-12) із завданням варіанту №25.',
        priority: 'high',
        status: 'todo',
        isPinned: false,
        dueDate: now.subtract(const Duration(hours: 3)), // Overdue!
        reminderInterval: '24_hours_before',
        projectId: 'p1',
        projectName: 'Навчання (ПДС)',
        projectColorHex: '#7C3AED',
        tags: [initialTags[0], initialTags[4]],
      ),
      TaskModel(
        id: 'task-4',
        title: 'Вечірнє тренування та розминка спини',
        description: '45 хвилин кардіо + базовий комплекс вправ на поставу.',
        priority: 'medium',
        status: 'todo',
        isPinned: false,
        dueDate: DateTime(now.year, now.month, now.day, 20, 30),
        projectId: 'p4',
        projectName: 'Здоровʼя та спорт',
        projectColorHex: '#EA580C',
        tags: [],
        subtasks: const [
          SubtaskModel(
            id: 'sub-4-1',
            taskId: 'task-4',
            title: 'Розминка 10 хв',
            isCompleted: false,
            orderIndex: 0,
          ),
          SubtaskModel(
            id: 'sub-4-2',
            taskId: 'task-4',
            title: 'Основна програма',
            isCompleted: false,
            orderIndex: 1,
          ),
        ],
      ),
      TaskModel(
        id: 'task-5',
        title: 'Налаштувати базовий репозиторій Git',
        description: 'Ініціалізація проєкту Flutter, очищення .gitignore та збереження початкової структури.',
        priority: 'low',
        status: 'completed',
        completedAt: now.subtract(const Duration(hours: 1)),
        isPinned: false,
        dueDate: now.subtract(const Duration(hours: 2)),
        projectId: 'p2',
        projectName: 'Робочі проєкти',
        projectColorHex: '#2563EB',
        tags: [initialTags[2]],
      ),
      TaskModel(
        id: 'task-6',
        title: 'Замовити новий записник для щоденного планування',
        description: 'Обрати блокнот формату А5 у крапку для методу Bullet Journal.',
        priority: 'low',
        status: 'todo',
        isPinned: false,
        dueDate: null, // No deadline
        projectId: 'p3',
        projectName: 'Особисте та дім',
        projectColorHex: '#059669',
        tags: [],
      ),
      // Historical completed tasks for GitHub-style Activity Heatmap & Streak
      TaskModel(
        id: 'task-hist-1',
        title: 'Оформити титульну сторінку та зміст звіту',
        priority: 'medium',
        status: 'completed',
        completedAt: now.subtract(const Duration(days: 1, hours: 2)), // Yesterday
        projectId: 'p1',
        projectName: 'Навчання (ПДС)',
      ),
      TaskModel(
        id: 'task-hist-2',
        title: 'Синхронізувати локальний кеш SQLite',
        priority: 'high',
        status: 'completed',
        completedAt: now.subtract(const Duration(days: 1, hours: 5)), // Yesterday
        projectId: 'p2',
        projectName: 'Робочі проєкти',
      ),
      TaskModel(
        id: 'task-hist-3',
        title: 'Перевірити схему 3NF для сутностей tasks і reminders',
        priority: 'critical',
        status: 'completed',
        completedAt: now.subtract(const Duration(days: 2, hours: 3)), // 2 days ago
        projectId: 'p1',
        projectName: 'Навчання (ПДС)',
      ),
      TaskModel(
        id: 'task-hist-4',
        title: 'Ранкова пробіжка 5 км у парку',
        priority: 'medium',
        status: 'completed',
        completedAt: now.subtract(const Duration(days: 3, hours: 4)), // 3 days ago
        projectId: 'p4',
        projectName: 'Здоровʼя та спорт',
      ),
      TaskModel(
        id: 'task-hist-5',
        title: 'Узгодити стек бібліотек: bloc, drift, slidable',
        priority: 'high',
        status: 'completed',
        completedAt: now.subtract(const Duration(days: 3, hours: 8)), // 3 days ago
        projectId: 'p2',
        projectName: 'Робочі проєкти',
      ),
      TaskModel(
        id: 'task-hist-6',
        title: 'Прибирання робочого столу та організація кабелів',
        priority: 'low',
        status: 'completed',
        completedAt: now.subtract(const Duration(days: 4, hours: 6)), // 4 days ago
        projectId: 'p3',
        projectName: 'Особисте та дім',
      ),
      TaskModel(
        id: 'task-hist-7',
        title: 'Скласти список літератури до теоретичного розділу',
        priority: 'medium',
        status: 'completed',
        completedAt: now.subtract(const Duration(days: 5, hours: 2)), // 5 days ago
        projectId: 'p1',
        projectName: 'Навчання (ПДС)',
      ),
      TaskModel(
        id: 'task-hist-8',
        title: 'Розробити Use Case діаграму в draw.io',
        priority: 'high',
        status: 'completed',
        completedAt: now.subtract(const Duration(days: 7, hours: 3)),
        projectId: 'p1',
        projectName: 'Навчання (ПДС)',
      ),
      TaskModel(
        id: 'task-hist-9',
        title: 'Налаштувати аналізатор коду analysis_options.yaml',
        priority: 'medium',
        status: 'completed',
        completedAt: now.subtract(const Duration(days: 9, hours: 4)),
        projectId: 'p2',
        projectName: 'Робочі проєкти',
      ),
      TaskModel(
        id: 'task-hist-10',
        title: 'Пройти опитування щодо якості навчального курсу',
        priority: 'low',
        status: 'completed',
        completedAt: now.subtract(const Duration(days: 12, hours: 2)),
        projectId: 'p1',
        projectName: 'Навчання (ПДС)',
      ),
      TaskModel(
        id: 'task-hist-11',
        title: 'Кардіо-тренування та вправи на прес',
        priority: 'medium',
        status: 'completed',
        completedAt: now.subtract(const Duration(days: 14, hours: 1)),
        projectId: 'p4',
        projectName: 'Здоровʼя та спорт',
      ),
      TaskModel(
        id: 'task-hist-12',
        title: 'Купити продукти та вітаміни на тиждень',
        priority: 'low',
        status: 'completed',
        completedAt: now.subtract(const Duration(days: 18, hours: 5)),
        projectId: 'p3',
        projectName: 'Особисте та дім',
      ),
      TaskModel(
        id: 'task-hist-13',
        title: 'Спроєктувати схему реплікації Cloud Firestore',
        priority: 'critical',
        status: 'completed',
        completedAt: now.subtract(const Duration(days: 22, hours: 3)),
        projectId: 'p2',
        projectName: 'Робочі проєкти',
      ),
    ];
  }
}
