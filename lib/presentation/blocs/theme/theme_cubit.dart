import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Manages the application's [ThemeMode] with safe local persistence.
class ThemeCubit extends Cubit<ThemeMode> {
  static const String _storageKey = 'app_theme_mode';
  final FlutterSecureStorage _storage;

  ThemeCubit({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage(),
        super(ThemeMode.light);

  /// Loads persisted theme mode from secure storage.
  /// Gracefully falls back to the current mode when storage is unavailable (e.g. in tests).
  Future<void> loadTheme() async {
    try {
      final raw = await _storage.read(key: _storageKey);
      if (raw == null || isClosed) return;

      final loaded = switch (raw) {
        'dark' => ThemeMode.dark,
        'system' => ThemeMode.system,
        'light' => ThemeMode.light,
        _ => null,
      };

      if (loaded != null && loaded != state && !isClosed) {
        emit(loaded);
      }
    } catch (_) {
      // Ignore missing platform plugin or storage read errors in tests
    }
  }

  /// Switches theme mode immediately and persists the choice.
  Future<void> setThemeMode(ThemeMode mode) async {
    if (state != mode) {
      emit(mode);
    }
    try {
      await _storage.write(key: _storageKey, value: mode.name);
    } catch (_) {
      // Ignore storage write errors when platform channels are unavailable
    }
  }
}
