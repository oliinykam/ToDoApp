import 'package:flutter_test/flutter_test.dart';
import 'package:prof_prac_todo/domain/usecases/validation_engine.dart';

void main() {
  group('Модульне тестування (Lab 11: Unit Testing - ValidationEngine)', () {
    test('UT-001: validateTitle повертає помилку для порожнього рядка або пробілів', () {
      expect(ValidationEngine.validateTitle(''), 'Назва завдання не може бути порожньою');
      expect(ValidationEngine.validateTitle('   '), 'Назва завдання не може бути порожньою');
      expect(ValidationEngine.validateTitle(null), 'Назва завдання не може бути порожньою');
    });

    test('UT-002: validateTitle перевіряє граничні значення довжини (макс 200 символів)', () {
      expect(ValidationEngine.validateTitle('a' * 200), isNull);
      expect(ValidationEngine.validateTitle('a' * 201), 'Назва не може перевищувати 200 символів');
      expect(ValidationEngine.validateTitle('Купити молоко'), isNull);
    });

    test('UT-003: validateDescription перевіряє ліміт опису (макс 5000 символів)', () {
      expect(ValidationEngine.validateDescription(null), isNull);
      expect(ValidationEngine.validateDescription('Короткий опис завдання'), isNull);
      expect(ValidationEngine.validateDescription('a' * 5000), isNull);
      expect(ValidationEngine.validateDescription('a' * 5001), 'Опис не може перевищувати 5000 символів');
    });

    test('UT-004: validateEmail відхиляє некоректний формат email (негативні тести)', () {
      expect(ValidationEngine.validateEmail(''), 'Email не може бути порожнім');
      expect(ValidationEngine.validateEmail('invalid-email'), 'Невірний формат email');
      expect(ValidationEngine.validateEmail('user@domain'), 'Невірний формат email');
      expect(ValidationEngine.validateEmail('@domain.com'), 'Невірний формат email');
    });

    test('UT-005: validateEmail успішно валідує коректну електронну адресу (позитивний тест)', () {
      expect(ValidationEngine.validateEmail('student@pnu.edu.ua'), isNull);
      expect(ValidationEngine.validateEmail('andrii.oliinyk.23@pnu.edu.ua'), isNull);
    });

    test('UT-006: validatePassword перевіряє мінімальну довжину пароля (>= 6 символів)', () {
      expect(ValidationEngine.validatePassword(''), 'Пароль не може бути порожнім');
      expect(ValidationEngine.validatePassword('12345'), 'Пароль повинен містити щонайменше 6 символів');
      expect(ValidationEngine.validatePassword('123456'), isNull);
      expect(ValidationEngine.validatePassword('secure_pass_2026'), isNull);
    });

    test('UT-007: validateConfirmPassword перевіряє збіг пароля та підтвердження', () {
      expect(ValidationEngine.validateConfirmPassword('pass123', ''), 'Підтвердження пароля не може бути порожнім');
      expect(ValidationEngine.validateConfirmPassword('pass123', 'different'), 'Паролі не співпадають');
      expect(ValidationEngine.validateConfirmPassword('pass123', 'pass123'), isNull);
    });

    test('UT-008: warnDueDate попереджає про вибір минулої дати', () {
      final past = DateTime.now().subtract(const Duration(hours: 2));
      final future = DateTime.now().add(const Duration(hours: 2));

      expect(ValidationEngine.warnDueDate(past), contains('минула'));
      expect(ValidationEngine.warnDueDate(future), isNull);
      expect(ValidationEngine.warnDueDate(null), isNull);
    });

    test('UT-009: validatePriority валідує допустимі значення enum пріоритетів', () {
      expect(ValidationEngine.validatePriority('low'), isNull);
      expect(ValidationEngine.validatePriority('medium'), isNull);
      expect(ValidationEngine.validatePriority('high'), isNull);
      expect(ValidationEngine.validatePriority('critical'), isNull);
      expect(ValidationEngine.validatePriority('unknown'), contains('Недійсний пріоритет'));
      expect(ValidationEngine.validatePriority(null), contains('Недійсний пріоритет'));
    });

    test('UT-010: validateColorHex перевіряє 6-символьний HEX-формат кольору', () {
      expect(ValidationEngine.validateColorHex('#2563EB'), isNull);
      expect(ValidationEngine.validateColorHex('#000000'), isNull);
      expect(ValidationEngine.validateColorHex('2563EB'), contains('Невірний формат кольору'));
      expect(ValidationEngine.validateColorHex('#XYZ123'), contains('Невірний формат кольору'));
      expect(ValidationEngine.validateColorHex('#FFF'), contains('Невірний формат кольору'));
    });
  });
}
