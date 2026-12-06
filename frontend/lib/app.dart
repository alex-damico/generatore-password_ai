import 'package:flutter/material.dart';

import 'core/constants/app_strings.dart';
import 'core/theme/app_theme.dart';
import 'services/password_generator_service.dart';
import 'ui/pages/password_generator_page.dart';

/// Root widget configuring the Material theme and injecting dependencies.
class PasswordGeneratorApp extends StatelessWidget {
  const PasswordGeneratorApp({this.service, super.key});

  final PasswordGeneratorService? service;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppStrings.appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: PasswordGeneratorPage(service: service),
    );
  }
}
