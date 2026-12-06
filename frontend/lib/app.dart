import 'package:flutter/material.dart';

import 'core/constants/app_strings.dart';
import 'core/theme/app_theme.dart';
import 'services/password_generator_service.dart';
import 'services/saved_password_service.dart';
import 'services/theme_storage.dart';
import 'state/theme_controller.dart';
import 'ui/pages/home_page.dart';

/// Root widget configuring light/dark Material themes, theme persistence, and dependencies.
class PasswordGeneratorApp extends StatefulWidget {
  const PasswordGeneratorApp({
    this.service,
    this.savedPasswordService,
    this.themeStorage,
    super.key,
  });

  final PasswordGeneratorService? service;
  final SavedPasswordService? savedPasswordService;
  final ThemeStorage? themeStorage;

  @override
  State<PasswordGeneratorApp> createState() => _PasswordGeneratorAppState();
}

class _PasswordGeneratorAppState extends State<PasswordGeneratorApp> {
  late final ThemeController _themeController;

  @override
  void initState() {
    super.initState();
    _themeController = ThemeController(storage: widget.themeStorage);
  }

  @override
  void dispose() {
    _themeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _themeController,
      builder: (context, _) {
        return MaterialApp(
          title: AppStrings.appTitle,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: _themeController.themeMode,
          home: HomePage(
            service: widget.service,
            savedPasswordService: widget.savedPasswordService,
            isDarkMode: _themeController.isDarkMode,
            onToggleTheme: _themeController.toggleTheme,
          ),
        );
      },
    );
  }
}
