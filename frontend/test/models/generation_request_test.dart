import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/models/generation_request.dart';
import 'package:frontend/models/generation_response.dart';

void main() {
  group('GenerationRequest serialization', () {
    test('serializes PasswordGenerationRequest to expected API JSON', () {
      const request = PasswordGenerationRequest(
        length: 20,
        includeNumbers: true,
        includeSymbols: false,
      );

      expect(request.toJson(), {
        'mode': 'password',
        'length': 20,
        'number': true,
        'symbol': false,
      });
    });

    test(
      'serializes PassphraseGenerationRequest preserving empty and space separators',
      () {
        const emptySeparatorRequest = PassphraseGenerationRequest(
          wordCount: 3,
          separator: '',
          capitalize: true,
          includeNumbers: false,
        );
        const spacedSeparatorRequest = PassphraseGenerationRequest(
          wordCount: 4,
          separator: ' - ',
          capitalize: false,
          includeNumbers: true,
        );

        expect(emptySeparatorRequest.toJson(), {
          'mode': 'passphrase',
          'wordCount': 3,
          'separator': '',
          'capitalize': true,
          'number': false,
        });
        expect(spacedSeparatorRequest.toJson(), {
          'mode': 'passphrase',
          'wordCount': 4,
          'separator': ' - ',
          'capitalize': false,
          'number': true,
        });
      },
    );
  });

  group('GenerationResponse deserialization', () {
    test('parses valid password response', () {
      final response = GenerationResponse.fromJson({
        'password': 'treno-nuvola-lampada-fiume',
      });

      expect(response.password, 'treno-nuvola-lampada-fiume');
    });

    test('throws FormatException when password field is missing or empty', () {
      expect(
        () => GenerationResponse.fromJson(<String, dynamic>{}),
        throwsFormatException,
      );
      expect(
        () => GenerationResponse.fromJson({'password': ''}),
        throwsFormatException,
      );
    });
  });
}
