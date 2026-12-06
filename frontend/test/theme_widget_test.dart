import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/app.dart';
import 'package:frontend/core/theme/app_theme.dart';
import 'package:frontend/services/theme_storage.dart';

void main() {
  testWidgets(
    'Switches between light and dark mode in real time and persists across restarts',
    (WidgetTester tester) async {
      final storage = InMemoryThemeStorage();

      await tester.pumpWidget(PasswordGeneratorApp(themeStorage: storage));

      // Starts in light mode by default
      expect(find.byTooltip('Passa alla modalità scura'), findsOneWidget);
      expect(
        Theme.of(tester.element(find.byType(Scaffold))).brightness,
        Brightness.light,
      );

      // Toggle to dark mode in real time
      await tester.tap(find.byTooltip('Passa alla modalità scura'));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Passa alla modalità chiara'), findsOneWidget);
      expect(
        Theme.of(tester.element(find.byType(Scaffold))).brightness,
        Brightness.dark,
      );
      expect(
        AppTheme.colorsOf(
          tester.element(find.byType(Scaffold)),
        ).scaffoldBackground,
        AppColorTokens.dark.scaffoldBackground,
      );
      expect(storage.readThemeMode(), ThemeMode.dark);

      // Simulate reopening the page with the same persisted storage
      await tester.pumpWidget(
        PasswordGeneratorApp(key: UniqueKey(), themeStorage: storage),
      );
      await tester.pumpAndSettle();

      expect(find.byTooltip('Passa alla modalità chiara'), findsOneWidget);
      expect(
        Theme.of(tester.element(find.byType(Scaffold))).brightness,
        Brightness.dark,
      );

      // Toggle back to light mode
      await tester.tap(find.byTooltip('Passa alla modalità chiara'));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Passa alla modalità scura'), findsOneWidget);
      expect(
        Theme.of(tester.element(find.byType(Scaffold))).brightness,
        Brightness.light,
      );
      expect(storage.readThemeMode(), ThemeMode.light);
    },
  );
}
