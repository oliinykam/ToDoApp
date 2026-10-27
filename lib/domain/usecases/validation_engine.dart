/// Pure domain validation engine — no Flutter, no Firebase, no SQLite dependencies.
///
/// All methods are static so they can be used from UseCases and the UI layer
/// without instantiating anything.
class ValidationEngine {
  ValidationEngine._();

  // ─── Task ──────────────────────────────────────────────────────────────────

  static const int _maxTitleLength = 200;
  static const int _maxDescriptionLength = 5000;

  static const List<String> _validPriorities = [
    'low', 'medium', 'high', 'critical'
  ];
  static const List<String> _validStatuses = [
    'todo', 'in_progress', 'completed', 'archived'
  ];

  /// Validates a task title.
  /// Returns null on success, or an error message string.
  static String? validateTitle(String? title) {
    if (title == null || title.trim().isEmpty) {
      return 'Назва завдання не може бути порожньою';
    }
    if (title.trim().length > _maxTitleLength) {
      return 'Назва не може перевищувати $_maxTitleLength символів';
    }
    return null;
  }

  /// Validates an optional task description.
  static String? validateDescription(String? description) {
    if (description != null &&
        description.trim().length > _maxDescriptionLength) {
      return 'Опис не може перевищувати $_maxDescriptionLength символів';
    }
    return null;
  }

  /// Validates that [priority] is one of the 4 allowed ENUM values.
  static String? validatePriority(String? priority) {
    if (priority == null || !_validPriorities.contains(priority)) {
      return 'Недійсний пріоритет: $priority';
    }
    return null;
  }

  /// Validates that [status] is one of the 4 allowed ENUM values.
  static String? validateStatus(String? status) {
    if (status == null || !_validStatuses.contains(status)) {
      return 'Недійсний статус: $status';
    }
    return null;
  }

  /// Warns if [dueDate] is in the past (does NOT block creation).
  /// Returns null if no due date is set (optional field).
  static String? warnDueDate(DateTime? dueDate) {
    if (dueDate == null) return null;
    if (dueDate.isBefore(DateTime.now())) {
      return 'Вказана дата вже минула — завдання одразу буде протермінованим';
    }
    return null;
  }

  // ─── Auth ─────────────────────────────────────────────────────────────────

  static final _emailRegex = RegExp(
    r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
  );

  /// Validates an email address (RFC 5322 simplified).
  static String? validateEmail(String? email) {
    if (email == null || email.trim().isEmpty) {
      return 'Email не може бути порожнім';
    }
    if (!_emailRegex.hasMatch(email.trim())) {
      return 'Невірний формат email';
    }
    return null;
  }

  /// Validates a password (min 6 characters).
  static String? validatePassword(String? password) {
    if (password == null || password.isEmpty) {
      return 'Пароль не може бути порожнім';
    }
    if (password.length < 6) {
      return 'Пароль повинен містити щонайменше 6 символів';
    }
    return null;
  }

  /// Validates that [confirmPassword] matches [password].
  static String? validateConfirmPassword(String? password, String? confirm) {
    if (confirm == null || confirm.isEmpty) {
      return 'Підтвердження пароля не може бути порожнім';
    }
    if (password != confirm) {
      return 'Паролі не співпадають';
    }
    return null;
  }

  // ─── Tag / Project ────────────────────────────────────────────────────────

  /// Validates a project/category name.
  static String? validateProjectName(String? name) {
    if (name == null || name.trim().isEmpty) {
      return 'Назва категорії не може бути порожньою';
    }
    if (name.trim().length > 100) {
      return 'Назва категорії не може перевищувати 100 символів';
    }
    return null;
  }

  /// Validates a tag name.
  static String? validateTagName(String? name) {
    if (name == null || name.trim().isEmpty) {
      return 'Назва мітки не може бути порожньою';
    }
    if (name.trim().length > 50) {
      return 'Назва мітки не може перевищувати 50 символів';
    }
    return null;
  }

  // ─── HEX colour ───────────────────────────────────────────────────────────

  static final _hexRegex = RegExp(r'^#([0-9A-Fa-f]{6})$');

  /// Validates a CSS hex colour string (e.g. `#2563EB`).
  static String? validateColorHex(String? hex) {
    if (hex == null || !_hexRegex.hasMatch(hex)) {
      return 'Невірний формат кольору (очікується #RRGGBB)';
    }
    return null;
  }
}
