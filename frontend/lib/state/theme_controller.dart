import 'package:flutter/material.dart';

import '../services/theme_storage.dart';

/// Manages the active [ThemeMode] and persists changes across sessions.
class ThemeController extends ChangeNotifier {
  ThemeController({ThemeStorage? storage})
    : _storage = storage ?? createThemeStorage() {
    final persisted = _storage.readThemeMode();
    if (persisted == ThemeMode.dark || persisted == ThemeMode.light) {
      _themeMode = persisted!;
    }
  }

  final ThemeStorage _storage;
  ThemeMode _themeMode = ThemeMode.light;

  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;

  /// Updates the active theme mode immediately and persists it to storage.
  void setThemeMode(ThemeMode mode) {
    if (_themeMode == mode) {
      return;
    }
    _themeMode = mode;
    _storage.writeThemeMode(mode);
    notifyListeners();
  }

  /// Toggles between light and dark theme modes in real time.
  void toggleTheme() {
    setThemeMode(isDarkMode ? ThemeMode.light : ThemeMode.dark);
  }
}
