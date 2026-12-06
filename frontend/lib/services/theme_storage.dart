import 'package:flutter/material.dart';

import 'theme_storage_stub.dart'
    if (dart.library.js_interop) 'theme_storage_web.dart';

/// Persistence contract for storing and retrieving the user's preferred theme mode.
abstract interface class ThemeStorage {
  ThemeMode? readThemeMode();

  void writeThemeMode(ThemeMode mode);
}

/// In-memory [ThemeStorage] implementation used on non-web platforms and in tests.
class InMemoryThemeStorage implements ThemeStorage {
  InMemoryThemeStorage([this._storedMode]);

  ThemeMode? _storedMode;

  @override
  ThemeMode? readThemeMode() => _storedMode;

  @override
  void writeThemeMode(ThemeMode mode) {
    _storedMode = mode;
  }
}

/// Serializes a [ThemeMode] to a stable storage value.
String encodeThemeMode(ThemeMode mode) {
  return switch (mode) {
    ThemeMode.dark => 'dark',
    ThemeMode.light => 'light',
    ThemeMode.system => 'system',
  };
}

/// Parses a stored string value back into a [ThemeMode], or `null` if unknown.
ThemeMode? decodeThemeMode(String? rawValue) {
  return switch (rawValue?.trim().toLowerCase()) {
    'dark' => ThemeMode.dark,
    'light' => ThemeMode.light,
    'system' => ThemeMode.system,
    _ => null,
  };
}

/// Creates the platform-appropriate [ThemeStorage] (browser `localStorage` on web).
ThemeStorage createThemeStorage() => createPlatformThemeStorage();
