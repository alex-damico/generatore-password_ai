import 'generator_mode.dart';

/// Base request payload sent to the password generation API.
sealed class GenerationRequest {
  const GenerationRequest();

  Map<String, dynamic> toJson();
}

/// Request payload for standard random password generation.
final class PasswordGenerationRequest extends GenerationRequest {
  const PasswordGenerationRequest({
    required this.length,
    required this.includeNumbers,
    required this.includeSymbols,
  });

  final int length;
  final bool includeNumbers;
  final bool includeSymbols;

  @override
  Map<String, dynamic> toJson() {
    return {
      'mode': GeneratorMode.password.apiValue,
      'length': length,
      'number': includeNumbers,
      'symbol': includeSymbols,
    };
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is PasswordGenerationRequest &&
            length == other.length &&
            includeNumbers == other.includeNumbers &&
            includeSymbols == other.includeSymbols;
  }

  @override
  int get hashCode => Object.hash(length, includeNumbers, includeSymbols);

  @override
  String toString() =>
      'PasswordGenerationRequest(length: $length, includeNumbers: $includeNumbers, includeSymbols: $includeSymbols)';
}

/// Request payload for Italian passphrase generation.
final class PassphraseGenerationRequest extends GenerationRequest {
  const PassphraseGenerationRequest({
    required this.wordCount,
    required this.separator,
    required this.capitalize,
    required this.includeNumbers,
  });

  final int wordCount;
  final String separator;
  final bool capitalize;
  final bool includeNumbers;

  @override
  Map<String, dynamic> toJson() {
    return {
      'mode': GeneratorMode.passphrase.apiValue,
      'wordCount': wordCount,
      'separator': separator,
      'capitalize': capitalize,
      'number': includeNumbers,
    };
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is PassphraseGenerationRequest &&
            wordCount == other.wordCount &&
            separator == other.separator &&
            capitalize == other.capitalize &&
            includeNumbers == other.includeNumbers;
  }

  @override
  int get hashCode =>
      Object.hash(wordCount, separator, capitalize, includeNumbers);

  @override
  String toString() =>
      'PassphraseGenerationRequest(wordCount: $wordCount, separator: "$separator", capitalize: $capitalize, includeNumbers: $includeNumbers)';
}
