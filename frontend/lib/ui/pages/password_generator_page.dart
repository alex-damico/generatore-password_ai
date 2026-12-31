import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_strings.dart';
import '../../models/generator_mode.dart';
import '../../services/password_generator_service.dart';
import '../../services/saved_password_service.dart';
import '../../state/password_generator_controller.dart';
import '../../state/saved_passwords_controller.dart';
import '../widgets/error_banner.dart';
import '../widgets/generator_header.dart';
import '../widgets/mode_selector.dart';
import '../widgets/passphrase_options_form.dart';
import '../widgets/password_options_form.dart';
import '../widgets/password_output_box.dart';
import '../widgets/save_password_section.dart';

/// Main generator view composing mode selection, options, output, generation, and saving.
class PasswordGeneratorPage extends StatefulWidget {
  const PasswordGeneratorPage({
    this.service,
    this.savedPasswordService,
    this.generatorController,
    this.savedPasswordsController,
    this.lengthController,
    this.wordCountController,
    this.separatorController,
    this.serviceNameController,
    this.usernameController,
    this.notesController,
    this.wrapInScaffold = true,
    super.key,
  });

  final PasswordGeneratorService? service;
  final SavedPasswordService? savedPasswordService;
  final PasswordGeneratorController? generatorController;
  final SavedPasswordsController? savedPasswordsController;
  final TextEditingController? lengthController;
  final TextEditingController? wordCountController;
  final TextEditingController? separatorController;
  final TextEditingController? serviceNameController;
  final TextEditingController? usernameController;
  final TextEditingController? notesController;
  final bool wrapInScaffold;

  @override
  State<PasswordGeneratorPage> createState() => _PasswordGeneratorPageState();
}

class _PasswordGeneratorPageState extends State<PasswordGeneratorPage> {
  late final PasswordGeneratorController _controller;
  late final bool _ownsGeneratorController;

  late final SavedPasswordsController _savedPasswordsController;
  late final bool _ownsSavedPasswordsController;

  late final TextEditingController _lengthController;
  late final bool _ownsLengthController;

  late final TextEditingController _wordCountController;
  late final bool _ownsWordCountController;

  late final TextEditingController _separatorController;
  late final bool _ownsSeparatorController;

  late final TextEditingController _serviceNameController;
  late final bool _ownsServiceNameController;

  late final TextEditingController _usernameController;
  late final bool _ownsUsernameController;

  late final TextEditingController _notesController;
  late final bool _ownsNotesController;

  @override
  void initState() {
    super.initState();

    if (widget.generatorController != null) {
      _controller = widget.generatorController!;
      _ownsGeneratorController = false;
    } else {
      final service = widget.service ?? HttpPasswordGeneratorService();
      _controller = PasswordGeneratorController(
        service: service,
        ownsService: widget.service == null,
      );
      _ownsGeneratorController = true;
    }

    if (widget.savedPasswordsController != null) {
      _savedPasswordsController = widget.savedPasswordsController!;
      _ownsSavedPasswordsController = false;
    } else {
      final savedService =
          widget.savedPasswordService ?? HttpSavedPasswordService();
      _savedPasswordsController = SavedPasswordsController(
        service: savedService,
        ownsService: widget.savedPasswordService == null,
      );
      _ownsSavedPasswordsController = true;
    }

    _ownsLengthController = widget.lengthController == null;
    _lengthController =
        widget.lengthController ??
        TextEditingController(text: _controller.lengthInput);

    _ownsWordCountController = widget.wordCountController == null;
    _wordCountController =
        widget.wordCountController ??
        TextEditingController(text: _controller.wordCountInput);

    _ownsSeparatorController = widget.separatorController == null;
    _separatorController =
        widget.separatorController ??
        TextEditingController(text: _controller.separatorInput);

    _ownsServiceNameController = widget.serviceNameController == null;
    _serviceNameController =
        widget.serviceNameController ?? TextEditingController();

    _ownsUsernameController = widget.usernameController == null;
    _usernameController = widget.usernameController ?? TextEditingController();

    _ownsNotesController = widget.notesController == null;
    _notesController = widget.notesController ?? TextEditingController();
  }

  @override
  void dispose() {
    if (_ownsLengthController) {
      _lengthController.dispose();
    }
    if (_ownsWordCountController) {
      _wordCountController.dispose();
    }
    if (_ownsSeparatorController) {
      _separatorController.dispose();
    }
    if (_ownsServiceNameController) {
      _serviceNameController.dispose();
    }
    if (_ownsUsernameController) {
      _usernameController.dispose();
    }
    if (_ownsNotesController) {
      _notesController.dispose();
    }
    if (_ownsGeneratorController) {
      _controller.dispose();
    }
    if (_ownsSavedPasswordsController) {
      _savedPasswordsController.dispose();
    }
    super.dispose();
  }

  void _handleModeChanged(GeneratorMode mode) {
    _controller.setMode(mode);
    _savedPasswordsController.clearSaveFeedback();
  }

  void _triggerGeneration() {
    _controller
      ..setLengthInput(_lengthController.text)
      ..setWordCountInput(_wordCountController.text)
      ..setSeparatorInput(_separatorController.text);
    _savedPasswordsController.clearSaveFeedback();

    unawaited(_controller.generate());
  }

  Future<void> _saveGeneratedPassword() async {
    final saved = await _savedPasswordsController.savePassword(
      serviceName: _serviceNameController.text,
      username: _usernameController.text,
      password: _controller.generatedPassword,
      notes: _notesController.text,
    );
    if (!saved || !mounted) {
      return;
    }
    _serviceNameController.clear();
    _usernameController.clear();
    _notesController.clear();
  }

  Future<void> _copyPassword() async {
    final value = _controller.generatedPassword;
    if (value.isEmpty) {
      return;
    }

    try {
      await Clipboard.setData(ClipboardData(text: value));
      if (!mounted) {
        return;
      }
      _showSnackBar(AppStrings.copiedSnackbar);
    } catch (_) {
      if (!mounted) {
        return;
      }
      _showSnackBar(AppStrings.copyFailedSnackbar);
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final content = Align(
      alignment: Alignment.topCenter,
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ListenableBuilder(
                listenable: Listenable.merge([
                  _controller,
                  _savedPasswordsController,
                ]),
                builder: (context, _) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const GeneratorHeader(),
                      const SizedBox(height: 16),
                      ModeSelector(
                        selectedMode: _controller.mode,
                        onModeChanged: _handleModeChanged,
                      ),
                      const SizedBox(height: 16),
                      PasswordOutputBox(
                        value: _controller.generatedPassword,
                        mode: _controller.mode,
                        onCopy: () => unawaited(_copyPassword()),
                      ),
                      const SizedBox(height: 16),
                      if (_controller.mode == GeneratorMode.password)
                        PasswordOptionsForm(
                          lengthController: _lengthController,
                          includeNumbers: _controller.includePasswordNumbers,
                          includeSymbols: _controller.includeSymbols,
                          onLengthChanged: _controller.setLengthInput,
                          onIncludeNumbersChanged:
                              _controller.setIncludePasswordNumbers,
                          onIncludeSymbolsChanged:
                              _controller.setIncludeSymbols,
                          onSubmit: _triggerGeneration,
                        )
                      else
                        PassphraseOptionsForm(
                          wordCountController: _wordCountController,
                          separatorController: _separatorController,
                          capitalizeWords: _controller.capitalizeWords,
                          includeNumbers: _controller.includePassphraseNumbers,
                          onWordCountChanged: _controller.setWordCountInput,
                          onSeparatorChanged: _controller.setSeparatorInput,
                          onCapitalizeChanged: _controller.setCapitalizeWords,
                          onIncludeNumbersChanged:
                              _controller.setIncludePassphraseNumbers,
                          onSubmit: _triggerGeneration,
                        ),
                      const SizedBox(height: 16),
                      if (_controller.errorMessage != null) ...[
                        ErrorBanner(message: _controller.errorMessage!),
                        const SizedBox(height: 16),
                      ],
                      SizedBox(
                        height: 48,
                        child: ElevatedButton(
                          onPressed: _controller.isLoading
                              ? null
                              : _triggerGeneration,
                          child: _controller.isLoading
                              ? SizedBox(
                                  height: 22,
                                  width: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      Theme.of(context).colorScheme.onPrimary,
                                    ),
                                  ),
                                )
                              : const Text(
                                  AppStrings.generateButtonLabel,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      SavePasswordSection(
                        serviceNameController: _serviceNameController,
                        usernameController: _usernameController,
                        notesController: _notesController,
                        isSaving: _savedPasswordsController.isSaving,
                        errorMessage:
                            _savedPasswordsController.saveErrorMessage,
                        successMessage:
                            _savedPasswordsController.saveSuccessMessage,
                        onInputChanged:
                            _savedPasswordsController.clearSaveFeedback,
                        onSave: () => unawaited(_saveGeneratedPassword()),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );

    if (!widget.wrapInScaffold) {
      return content;
    }

    return Scaffold(body: content);
  }
}
