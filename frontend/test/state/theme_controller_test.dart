import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/services/theme_storage.dart';
import 'package:frontend/state/theme_controller.dart';

void main() {
  group('ThemeStorage encoding/decoding', () {
    test('encodes and decodes light and dark theme modes', () {
      expect(encodeThemeMode(ThemeMode.light), 'light');
      expect(encodeThemeMode(ThemeMode.dark), 'dark');

      expect(decodeThemeMode('light'), ThemeMode.light);
      expect(decodeThemeMode('DARK'), ThemeMode.dark);
      expect(decodeThemeMode(' unknown '), isNull);
      expect(decodeThemeMode(null), isNull);
    });
  });

  group('ThemeController', () {
    test(
      'defaults to ThemeMode.light when storage has no saved preference',
      () {
        final storage = InMemoryThemeStorage();
        final controller = ThemeController(storage: storage);

        expect(controller.themeMode, ThemeMode.light);
        expect(controller.isDarkMode, isFalse);

        controller.dispose();
      },
    );

    test('restores ThemeMode.dark from storage on initialization', () {
      final storage = InMemoryThemeStorage(ThemeMode.dark);
      final controller = ThemeController(storage: storage);

      expect(controller.themeMode, ThemeMode.dark);
      expect(controller.isDarkMode, isTrue);

      controller.dispose();
    });

    test(
      'toggles theme mode in real time, notifies listeners, and persists',
      () {
        final storage = InMemoryThemeStorage();
        final controller = ThemeController(storage: storage);
        var notificationCount = 0;
        controller.addListener(() => notificationCount++);

        controller.toggleTheme();
        expect(controller.themeMode, ThemeMode.dark);
        expect(controller.isDarkMode, isTrue);
        expect(storage.readThemeMode(), ThemeMode.dark);
        expect(notificationCount, 1);

        controller.toggleTheme();
        expect(controller.themeMode, ThemeMode.light);
        expect(controller.isDarkMode, isFalse);
        expect(storage.readThemeMode(), ThemeMode.light);
        expect(notificationCount, 2);

        controller.dispose();
      },
    );
  });
}
