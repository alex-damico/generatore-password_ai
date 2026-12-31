import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../services/password_generator_service.dart';
import '../../services/saved_password_service.dart';
import '../../state/password_generator_controller.dart';
import '../../state/saved_passwords_controller.dart';
import 'password_generator_page.dart';
import 'saved_passwords_page.dart';

/// Primary navigation destinations in the application shell.
enum AppDestination { generator, savedPasswords }

/// Top-level application shell providing navigation between Generator and Saved Services.
class HomePage extends StatefulWidget {
  const HomePage({
    this.service,
    this.savedPasswordService,
    this.isDarkMode = false,
    this.onToggleTheme,
    super.key,
  });

  final PasswordGeneratorService? service;
  final SavedPasswordService? savedPasswordService;
  final bool isDarkMode;
  final VoidCallback? onToggleTheme;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  AppDestination _currentDestination = AppDestination.generator;

  late final PasswordGeneratorController _generatorController;
  late final SavedPasswordsController _savedPasswordsController;

  late final TextEditingController _lengthController;
  late final TextEditingController _wordCountController;
  late final TextEditingController _separatorController;
  late final TextEditingController _serviceNameController;
  late final TextEditingController _usernameController;
  late final TextEditingController _notesController;

  @override
  void initState() {
    super.initState();

    final generatorService = widget.service ?? HttpPasswordGeneratorService();
    _generatorController = PasswordGeneratorController(
      service: generatorService,
      ownsService: widget.service == null,
    );

    final savedService =
        widget.savedPasswordService ?? HttpSavedPasswordService();
    _savedPasswordsController = SavedPasswordsController(
      service: savedService,
      ownsService: widget.savedPasswordService == null,
    );

    _lengthController = TextEditingController(
      text: _generatorController.lengthInput,
    );
    _wordCountController = TextEditingController(
      text: _generatorController.wordCountInput,
    );
    _separatorController = TextEditingController(
      text: _generatorController.separatorInput,
    );
    _serviceNameController = TextEditingController();
    _usernameController = TextEditingController();
    _notesController = TextEditingController();
  }

  @override
  void dispose() {
    _lengthController.dispose();
    _wordCountController.dispose();
    _separatorController.dispose();
    _serviceNameController.dispose();
    _usernameController.dispose();
    _notesController.dispose();
    _generatorController.dispose();
    _savedPasswordsController.dispose();
    super.dispose();
  }

  void _selectDestination(AppDestination destination) {
    if (_currentDestination == destination) {
      if (destination == AppDestination.savedPasswords) {
        unawaited(_savedPasswordsController.loadSavedPasswords());
      }
      return;
    }

    setState(() {
      _currentDestination = destination;
    });

    if (destination == AppDestination.savedPasswords) {
      unawaited(_savedPasswordsController.loadSavedPasswords());
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colorsOf(context);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: colors.appBarSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 56,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
        title: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _NavButton(
                  label: AppStrings.navGenerator,
                  icon: Icons.vpn_key_rounded,
                  isSelected: _currentDestination == AppDestination.generator,
                  onPressed: () => _selectDestination(AppDestination.generator),
                ),
                const SizedBox(width: 8),
                _NavButton(
                  label: AppStrings.navSavedServices,
                  icon: Icons.bookmarks_rounded,
                  isSelected:
                      _currentDestination == AppDestination.savedPasswords,
                  onPressed: () =>
                      _selectDestination(AppDestination.savedPasswords),
                ),
              ],
            ),
          ),
        ),
        actions: [
          if (widget.onToggleTheme != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: IconButton(
                onPressed: widget.onToggleTheme,
                tooltip: widget.isDarkMode
                    ? AppStrings.switchToLightModeTooltip
                    : AppStrings.switchToDarkModeTooltip,
                icon: Icon(
                  widget.isDarkMode
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined,
                ),
              ),
            ),
        ],
      ),
      body: _currentDestination == AppDestination.generator
          ? PasswordGeneratorPage(
              generatorController: _generatorController,
              savedPasswordsController: _savedPasswordsController,
              lengthController: _lengthController,
              wordCountController: _wordCountController,
              separatorController: _separatorController,
              serviceNameController: _serviceNameController,
              usernameController: _usernameController,
              notesController: _notesController,
              wrapInScaffold: false,
            )
          : SavedPasswordsPage(controller: _savedPasswordsController),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colorsOf(context);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
    );

    if (isSelected) {
      return Semantics(
        selected: true,
        child: FilledButton.tonalIcon(
          onPressed: onPressed,
          style: FilledButton.styleFrom(shape: shape),
          icon: Icon(icon, size: 18),
          label: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      );
    }

    return Semantics(
      selected: false,
      child: TextButton.icon(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: colors.textSecondary,
          shape: shape,
        ),
        icon: Icon(icon, size: 18),
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
      ),
    );
  }
}
