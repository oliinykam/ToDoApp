import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prof_prac_todo/presentation/blocs/theme/theme_cubit.dart';

class _FakeSecureStorage extends FlutterSecureStorage {
  final Map<String, String> _store = {};
  bool shouldThrow = false;

  @override
  Future<String?> read({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (shouldThrow) throw Exception('Platform channel unavailable');
    return _store[key];
  }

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
    if (shouldThrow) throw Exception('Platform channel unavailable');
    if (value == null) {
      _store.remove(key);
    } else {
      _store[key] = value;
    }
  }
}

void main() {
  group('ThemeCubit Tests', () {
    test('Initial state is ThemeMode.light', () {
      final cubit = ThemeCubit(storage: _FakeSecureStorage());
      expect(cubit.state, ThemeMode.light);
      cubit.close();
    });

    test('setThemeMode updates state and persists value', () async {
      final storage = _FakeSecureStorage();
      final cubit = ThemeCubit(storage: storage);

      await cubit.setThemeMode(ThemeMode.dark);
      expect(cubit.state, ThemeMode.dark);

      final reloadedCubit = ThemeCubit(storage: storage);
      await reloadedCubit.loadTheme();
      expect(reloadedCubit.state, ThemeMode.dark);

      await cubit.setThemeMode(ThemeMode.system);
      expect(cubit.state, ThemeMode.system);

      await reloadedCubit.loadTheme();
      expect(reloadedCubit.state, ThemeMode.system);

      await cubit.close();
      await reloadedCubit.close();
    });

    test('loadTheme and setThemeMode do not throw when storage fails', () async {
      final storage = _FakeSecureStorage()..shouldThrow = true;
      final cubit = ThemeCubit(storage: storage);

      await expectLater(cubit.loadTheme(), completes);
      expect(cubit.state, ThemeMode.light);

      await expectLater(cubit.setThemeMode(ThemeMode.dark), completes);
      expect(cubit.state, ThemeMode.dark);

      await cubit.close();
    });
  });
}
