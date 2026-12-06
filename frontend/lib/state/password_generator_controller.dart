import 'package:flutter/foundation.dart';

import '../core/config/app_config.dart';
import '../core/constants/app_strings.dart';
import '../models/generation_request.dart';
import '../models/generation_response.dart';
import '../models/generator_mode.dart';
import '../services/password_generator_service.dart';

/// Holds UI state and orchestrates password/passphrase generation requests.
class PasswordGeneratorController extends ChangeNotifier {
  PasswordGeneratorController({
    required PasswordGeneratorService service,
    bool ownsService = false,
  }) : _service = service,
       _ownsService = ownsService;

  final PasswordGeneratorService _service;
  final bool _ownsService;

  GeneratorMode _mode = GeneratorMode.password;
  String _lengthInput = '${AppConfig.defaultPasswordLength}';
  bool _includePasswordNumbers = true;
  bool _includeSymbols = true;

  String _wordCountInput = '${AppConfig.defaultWordCount}';
  String _separatorInput = AppConfig.defaultSeparator;
  bool _capitalizeWords = false;
  bool _includePassphraseNumbers = false;

  String _generatedPassword = '';
  bool _isLoading = false;
  String? _errorMessage;
  bool _isDisposed = false;

  GeneratorMode get mode => _mode;
  String get lengthInput => _lengthInput;
  bool get includePasswordNumbers => _includePasswordNumbers;
  bool get includeSymbols => _includeSymbols;

  String get wordCountInput => _wordCountInput;
  String get separatorInput => _separatorInput;
  bool get capitalizeWords => _capitalizeWords;
  bool get includePassphraseNumbers => _includePassphraseNumbers;

  String get generatedPassword => _generatedPassword;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  void setMode(GeneratorMode newMode) {
    if (_mode == newMode && _errorMessage == null) {
      return;
    }
    _mode = newMode;
    _errorMessage = null;
    _safeNotifyListeners();
  }

  void setLengthInput(String value) {
    _lengthInput = value;
  }

  void setIncludePasswordNumbers(bool value) {
    if (_includePasswordNumbers == value) {
      return;
    }
    _includePasswordNumbers = value;
    _safeNotifyListeners();
  }

  void setIncludeSymbols(bool value) {
    if (_includeSymbols == value) {
      return;
    }
    _includeSymbols = value;
    _safeNotifyListeners();
  }

  void setWordCountInput(String value) {
    _wordCountInput = value;
  }

  void setSeparatorInput(String value) {
    _separatorInput = value;
  }

  void setCapitalizeWords(bool value) {
    if (_capitalizeWords == value) {
      return;
    }
    _capitalizeWords = value;
    _safeNotifyListeners();
  }

  void setIncludePassphraseNumbers(bool value) {
    if (_includePassphraseNumbers == value) {
      return;
    }
    _includePassphraseNumbers = value;
    _safeNotifyListeners();
  }

  /// Builds a strongly typed request matching the currently active mode.
  GenerationRequest buildRequest() {
    switch (_mode) {
      case GeneratorMode.password:
        final length =
            int.tryParse(_lengthInput.trim()) ??
            AppConfig.defaultPasswordLength;
        return PasswordGenerationRequest(
          length: length,
          includeNumbers: _includePasswordNumbers,
          includeSymbols: _includeSymbols,
        );
      case GeneratorMode.passphrase:
        final wordCount =
            int.tryParse(_wordCountInput.trim()) ?? AppConfig.defaultWordCount;
        return PassphraseGenerationRequest(
          wordCount: wordCount,
          separator: _separatorInput,
          capitalize: _capitalizeWords,
          includeNumbers: _includePassphraseNumbers,
        );
    }
  }

  Future<void> generate() async {
    if (_isLoading) {
      return;
    }

    _isLoading = true;
    _errorMessage = null;
    _safeNotifyListeners();

    try {
      final password = await _service.generate(buildRequest());
      _generatedPassword = password;
    } on PasswordGenerationException catch (error) {
      _errorMessage = error.message;
    } catch (_) {
      _errorMessage = AppStrings.networkError;
    } finally {
      _isLoading = false;
      _safeNotifyListeners();
    }
  }

  void _safeNotifyListeners() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    if (_ownsService) {
      _service.dispose();
    }
    super.dispose();
  }
}
