import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

void main() {
  runApp(const PasswordGeneratorApp());
}

/// Supported generation modes matching the backend API contract.
enum GeneratorMode { password, passphrase }

class PasswordGeneratorApp extends StatelessWidget {
  const PasswordGeneratorApp({super.key, this.httpClient});

  final http.Client? httpClient;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Generatore Password',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF4F46E5),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF8FAFC),
        fontFamily: 'Roboto',
      ),
      home: PasswordGeneratorPage(httpClient: httpClient),
    );
  }
}

class PasswordGeneratorPage extends StatefulWidget {
  const PasswordGeneratorPage({super.key, this.httpClient});

  final http.Client? httpClient;

  @override
  State<PasswordGeneratorPage> createState() => _PasswordGeneratorPageState();
}

class _PasswordGeneratorPageState extends State<PasswordGeneratorPage> {
  static const int _defaultLength = 16;
  static const int _defaultWordCount = 4;
  static const String _defaultSeparator = '-';
  static final Uri _apiEndpoint = Uri.parse(
    'http://localhost:5000/genera-password',
  );

  final TextEditingController _lengthController = TextEditingController(
    text: '$_defaultLength',
  );
  final TextEditingController _wordCountController = TextEditingController(
    text: '$_defaultWordCount',
  );
  final TextEditingController _separatorController = TextEditingController(
    text: _defaultSeparator,
  );

  GeneratorMode _selectedMode = GeneratorMode.password;
  bool _includePasswordNumbers = true;
  bool _includeSymbols = true;
  bool _capitalizeWords = false;
  bool _includePassphraseNumbers = false;
  String _generatedPassword = '';
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _lengthController.dispose();
    _wordCountController.dispose();
    _separatorController.dispose();
    super.dispose();
  }

  /// Builds the JSON payload according to the currently selected mode.
  Map<String, dynamic> _buildRequestPayload() {
    if (_selectedMode == GeneratorMode.passphrase) {
      final int wordCount =
          int.tryParse(_wordCountController.text.trim()) ?? _defaultWordCount;
      return {
        'mode': 'passphrase',
        'wordCount': wordCount,
        'separator': _separatorController.text,
        'capitalize': _capitalizeWords,
        'number': _includePassphraseNumbers,
      };
    }

    final int length =
        int.tryParse(_lengthController.text.trim()) ?? _defaultLength;
    return {
      'mode': 'password',
      'length': length,
      'number': _includePasswordNumbers,
      'symbol': _includeSymbols,
    };
  }

  /// Extracts a human-readable error message from a non-200 HTTP response.
  String _extractErrorMessage(http.Response response) {
    try {
      final dynamic decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic> && decoded['error'] is String) {
        final String backendError = (decoded['error'] as String).trim();
        if (backendError.isNotEmpty) {
          return backendError;
        }
      }
    } catch (_) {
      // Fallback to HTTP status code when response body is not valid JSON.
    }
    return 'Errore del server: ${response.statusCode}';
  }

  Future<http.Response> _postGenerateRequest(Map<String, dynamic> payload) {
    const headers = {'Content-Type': 'application/json'};
    final body = jsonEncode(payload);

    if (widget.httpClient != null) {
      return widget.httpClient!.post(
        _apiEndpoint,
        headers: headers,
        body: body,
      );
    }
    return http.post(_apiEndpoint, headers: headers, body: body);
  }

  Future<void> _generatePassword() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final payload = _buildRequestPayload();

    try {
      final response = await _postGenerateRequest(payload);

      if (!mounted) {
        return;
      }

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        setState(() {
          _generatedPassword = data['password'] as String? ?? '';
        });
      } else {
        setState(() {
          _errorMessage = _extractErrorMessage(response);
        });
      }
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = 'Impossibile contattare il server: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _copyPassword() {
    if (_generatedPassword.isNotEmpty) {
      Clipboard.setData(ClipboardData(text: _generatedPassword));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password copiata negli appunti!'),
          duration: Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Widget _buildPasswordOptions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Length input field
        TextField(
          controller: _lengthController,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            labelText: 'Lunghezza',
            hintText: 'Es. 16 (max 256)',
            prefixIcon: const Icon(Icons.straighten_rounded),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            filled: true,
            fillColor: const Color(0xFFF8FAFC),
          ),
        ),
        const SizedBox(height: 12),

        // Password options checkboxes
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFE2E8F0)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              CheckboxListTile(
                title: const Text(
                  'Includi Numeri',
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF334155),
                  ),
                ),
                value: _includePasswordNumbers,
                onChanged: (val) {
                  setState(() {
                    _includePasswordNumbers = val ?? false;
                  });
                },
                controlAffinity: ListTileControlAffinity.leading,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
                ),
              ),
              const Divider(height: 1, color: Color(0xFFE2E8F0)),
              CheckboxListTile(
                title: const Text(
                  'Includi Simboli',
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF334155),
                  ),
                ),
                value: _includeSymbols,
                onChanged: (val) {
                  setState(() {
                    _includeSymbols = val ?? false;
                  });
                },
                controlAffinity: ListTileControlAffinity.leading,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(12),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPassphraseOptions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Word count and separator input fields side by side
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _wordCountController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  labelText: 'Numero di Parole',
                  hintText: '2 - 20',
                  prefixIcon: const Icon(Icons.format_list_numbered_rounded),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: const Color(0xFFF8FAFC),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _separatorController,
                decoration: InputDecoration(
                  labelText: 'Separatore',
                  hintText: 'Es. -, _, .',
                  prefixIcon: const Icon(Icons.space_bar_rounded),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: const Color(0xFFF8FAFC),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Passphrase options checkboxes
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFE2E8F0)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              CheckboxListTile(
                title: const Text(
                  'Iniziali Maiuscole',
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF334155),
                  ),
                ),
                value: _capitalizeWords,
                onChanged: (val) {
                  setState(() {
                    _capitalizeWords = val ?? false;
                  });
                },
                controlAffinity: ListTileControlAffinity.leading,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
                ),
              ),
              const Divider(height: 1, color: Color(0xFFE2E8F0)),
              CheckboxListTile(
                title: const Text(
                  'Includi Numeri',
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF334155),
                  ),
                ),
                value: _includePassphraseNumbers,
                onChanged: (val) {
                  setState(() {
                    _includePassphraseNumbers = val ?? false;
                  });
                },
                controlAffinity: ListTileControlAffinity.leading,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(12),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Card(
              elevation: 4,
              shadowColor: Colors.black12,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header with icon and title
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary.withValues(
                              alpha: 0.1,
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.lock_rounded,
                            color: theme.colorScheme.primary,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Generatore Password',
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF1E293B),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Crea password e passphrase sicure',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: const Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Mode selector
                    SegmentedButton<GeneratorMode>(
                      segments: const [
                        ButtonSegment<GeneratorMode>(
                          value: GeneratorMode.password,
                          label: Text('Password'),
                          icon: Icon(Icons.password_rounded),
                        ),
                        ButtonSegment<GeneratorMode>(
                          value: GeneratorMode.passphrase,
                          label: Text('Passphrase'),
                          icon: Icon(Icons.short_text_rounded),
                        ),
                      ],
                      selected: {_selectedMode},
                      onSelectionChanged: (selection) {
                        setState(() {
                          _selectedMode = selection.first;
                          _errorMessage = null;
                        });
                      },
                    ),
                    const SizedBox(height: 16),

                    // Generated password display box
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: SelectableText(
                              _generatedPassword.isEmpty
                                  ? (_selectedMode == GeneratorMode.passphrase
                                        ? 'La passphrase apparirà qui'
                                        : 'La password apparirà qui')
                                  : _generatedPassword,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: _generatedPassword.isEmpty
                                    ? FontWeight.normal
                                    : FontWeight.w600,
                                fontFamily: _generatedPassword.isEmpty
                                    ? null
                                    : 'Courier',
                                color: _generatedPassword.isEmpty
                                    ? const Color(0xFF94A3B8)
                                    : const Color(0xFF0F172A),
                              ),
                            ),
                          ),
                          if (_generatedPassword.isNotEmpty)
                            IconButton(
                              icon: const Icon(Icons.copy_rounded, size: 20),
                              tooltip: 'Copia password',
                              onPressed: _copyPassword,
                              color: theme.colorScheme.primary,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Mode-specific configuration options
                    if (_selectedMode == GeneratorMode.password)
                      _buildPasswordOptions()
                    else
                      _buildPassphraseOptions(),

                    const SizedBox(height: 20),

                    // Error message
                    if (_errorMessage != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFFECACA)),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.error_outline,
                              color: Color(0xFFEF4444),
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _errorMessage!,
                                style: const TextStyle(
                                  color: Color(0xFFB91C1C),
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Generate Password button
                    SizedBox(
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _generatePassword,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: theme.colorScheme.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 2,
                        ),
                        child: _isLoading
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
                                'Genera Password',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
