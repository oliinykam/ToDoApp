import 'package:flutter_test/flutter_test.dart';
import 'package:prof_prac_todo/domain/usecases/validation_engine.dart';

void main() {
  group('ValidationEngine Tests', () {
    test('validateTitle checks required length', () {
      expect(ValidationEngine.validateTitle(''), 'Назва завдання не може бути порожньою');
      expect(ValidationEngine.validateTitle('   '), 'Назва завдання не може бути порожньою');
      expect(ValidationEngine.validateTitle('a' * 201), 'Назва не може перевищувати 200 символів');
      expect(ValidationEngine.validateTitle('Купити молоко'), isNull);
    });

    test('validateEmail checks RFC 5322 regex format', () {
      expect(ValidationEngine.validateEmail(''), 'Email не може бути порожнім');
      expect(ValidationEngine.validateEmail('invalid-email'), 'Невірний формат email');
      expect(ValidationEngine.validateEmail('user@domain'), 'Невірний формат email');
      expect(ValidationEngine.validateEmail('andrii.oliinyk.23@pnu.edu.ua'), isNull);
    });

    test('validatePassword checks minimum 6 characters', () {
      expect(ValidationEngine.validatePassword(''), 'Пароль не може бути порожнім');
      expect(ValidationEngine.validatePassword('12345'), 'Пароль повинен містити щонайменше 6 символів');
      expect(ValidationEngine.validatePassword('secure123'), isNull);
    });

    test('validateConfirmPassword checks match', () {
      expect(ValidationEngine.validateConfirmPassword('pass123', 'different'), 'Паролі не співпадають');
      expect(ValidationEngine.validateConfirmPassword('pass123', 'pass123'), isNull);
    });

    test('warnDueDate warns on past dates', () {
      final past = DateTime.now().subtract(const Duration(hours: 2));
      final future = DateTime.now().add(const Duration(hours: 2));

      expect(ValidationEngine.warnDueDate(past), contains('минула'));
      expect(ValidationEngine.warnDueDate(future), isNull);
      expect(ValidationEngine.warnDueDate(null), isNull);
    });

    test('validatePriority checks valid enum values', () {
      expect(ValidationEngine.validatePriority('low'), isNull);
      expect(ValidationEngine.validatePriority('medium'), isNull);
      expect(ValidationEngine.validatePriority('high'), isNull);
      expect(ValidationEngine.validatePriority('critical'), isNull);
      expect(ValidationEngine.validatePriority('unknown'), contains('Недійсний пріоритет'));
    });

    test('validateColorHex checks 6-char hex notation', () {
      expect(ValidationEngine.validateColorHex('#2563EB'), isNull);
      expect(ValidationEngine.validateColorHex('2563EB'), contains('Невірний формат кольору'));
      expect(ValidationEngine.validateColorHex('#XYZ123'), contains('Невірний формат кольору'));
    });
  });
}
