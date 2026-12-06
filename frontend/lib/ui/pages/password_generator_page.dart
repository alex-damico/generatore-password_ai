import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_strings.dart';
import '../../models/generator_mode.dart';
import '../../services/password_generator_service.dart';
import '../../state/password_generator_controller.dart';
import '../widgets/error_banner.dart';
import '../widgets/generator_header.dart';
import '../widgets/mode_selector.dart';
import '../widgets/passphrase_options_form.dart';
import '../widgets/password_options_form.dart';
import '../widgets/password_output_box.dart';

/// Main screen composing mode selection, options, output display, and submit action.
class PasswordGeneratorPage extends StatefulWidget {
  const PasswordGeneratorPage({this.service, super.key});

  final PasswordGeneratorService? service;

  @override
  State<PasswordGeneratorPage> createState() => _PasswordGeneratorPageState();
}

class _PasswordGeneratorPageState extends State<PasswordGeneratorPage> {
  late final PasswordGeneratorController _controller;
  late final TextEditingController _lengthController;
  late final TextEditingController _wordCountController;
  late final TextEditingController _separatorController;

  @override
  void initState() {
    super.initState();

    final service = widget.service ?? HttpPasswordGeneratorService();
    _controller = PasswordGeneratorController(
      service: service,
      ownsService: widget.service == null,
    );

    _lengthController = TextEditingController(text: _controller.lengthInput);
    _wordCountController = TextEditingController(
      text: _controller.wordCountInput,
    );
    _separatorController = TextEditingController(
      text: _controller.separatorInput,
    );
  }

  @override
  void dispose() {
    _lengthController.dispose();
    _wordCountController.dispose();
    _separatorController.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _triggerGeneration() {
    _controller
      ..setLengthInput(_lengthController.text)
      ..setWordCountInput(_wordCountController.text)
      ..setSeparatorInput(_separatorController.text);

    unawaited(_controller.generate());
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
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: ListenableBuilder(
                  listenable: _controller,
                  builder: (context, _) {
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const GeneratorHeader(),
                        const SizedBox(height: 16),
                        ModeSelector(
                          selectedMode: _controller.mode,
                          onModeChanged: _controller.setMode,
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
                            includeNumbers:
                                _controller.includePassphraseNumbers,
                            onWordCountChanged: _controller.setWordCountInput,
                            onSeparatorChanged: _controller.setSeparatorInput,
                            onCapitalizeChanged: _controller.setCapitalizeWords,
                            onIncludeNumbersChanged:
                                _controller.setIncludePassphraseNumbers,
                            onSubmit: _triggerGeneration,
                          ),
                        const SizedBox(height: 20),
                        if (_controller.errorMessage != null) ...[
                          ErrorBanner(message: _controller.errorMessage!),
                          const SizedBox(height: 16),
                        ],
                        SizedBox(
                          height: 50,
                          child: ElevatedButton(
                            onPressed: _controller.isLoading
                                ? null
                                : _triggerGeneration,
                            child: _controller.isLoading
                                ? const SizedBox(
                                    height: 22,
                                    width: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        Colors.white,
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
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
