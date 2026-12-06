import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/models/generation_request.dart';
import 'package:frontend/models/generation_response.dart';
import 'package:frontend/models/generator_mode.dart';
import 'package:frontend/services/password_generator_service.dart';
import 'package:frontend/state/password_generator_controller.dart';

class _FakePasswordGeneratorService implements PasswordGeneratorService {
  _FakePasswordGeneratorService({required this.handler});

  final Future<String> Function(GenerationRequest request) handler;
  final List<GenerationRequest> capturedRequests = [];
  bool disposed = false;

  @override
  Future<String> generate(GenerationRequest request) {
    capturedRequests.add(request);
    return handler(request);
  }

  @override
  void dispose() {
    disposed = true;
  }
}

void main() {
  group('PasswordGeneratorController', () {
    test('initializes with expected defaults for both modes', () {
      final service = _FakePasswordGeneratorService(
        handler: (_) async => 'unused',
      );
      final controller = PasswordGeneratorController(service: service);

      expect(controller.mode, GeneratorMode.password);
      expect(controller.lengthInput, '16');
      expect(controller.includePasswordNumbers, isTrue);
      expect(controller.includeSymbols, isTrue);

      expect(controller.wordCountInput, '4');
      expect(controller.separatorInput, '-');
      expect(controller.capitalizeWords, isFalse);
      expect(controller.includePassphraseNumbers, isFalse);

      expect(controller.generatedPassword, isEmpty);
      expect(controller.isLoading, isFalse);
      expect(controller.errorMessage, isNull);

      controller.dispose();
    });

    test(
      'preserves mode options independently and clears errors on mode switch',
      () async {
        final service = _FakePasswordGeneratorService(
          handler: (_) async {
            throw const PasswordGenerationException(
              'Word count must be between 2 and 20.',
              statusCode: 400,
            );
          },
        );
        final controller = PasswordGeneratorController(service: service);

        controller
          ..setMode(GeneratorMode.passphrase)
          ..setWordCountInput('1')
          ..setSeparatorInput('_')
          ..setCapitalizeWords(true)
          ..setIncludePassphraseNumbers(true);

        await controller.generate();
        expect(controller.errorMessage, 'Word count must be between 2 and 20.');

        // Switching back to password clears the error and preserves password defaults.
        controller.setMode(GeneratorMode.password);
        expect(controller.errorMessage, isNull);
        expect(controller.includePasswordNumbers, isTrue);
        expect(controller.includeSymbols, isTrue);
        expect(
          controller.buildRequest(),
          const PasswordGenerationRequest(
            length: 16,
            includeNumbers: true,
            includeSymbols: true,
          ),
        );

        // Switching back to passphrase retains prior passphrase values.
        controller.setMode(GeneratorMode.passphrase);
        expect(
          controller.buildRequest(),
          const PassphraseGenerationRequest(
            wordCount: 1,
            separator: '_',
            capitalize: true,
            includeNumbers: true,
          ),
        );

        controller.dispose();
      },
    );

    test(
      'updates generatedPassword on success and disposes owned service',
      () async {
        final service = _FakePasswordGeneratorService(
          handler: (_) async => 'treno-nuvola-lampada-fiume',
        );
        final controller = PasswordGeneratorController(
          service: service,
          ownsService: true,
        );

        controller.setMode(GeneratorMode.passphrase);
        await controller.generate();

        expect(controller.generatedPassword, 'treno-nuvola-lampada-fiume');
        expect(controller.errorMessage, isNull);
        expect(controller.isLoading, isFalse);
        expect(service.capturedRequests, [
          const PassphraseGenerationRequest(
            wordCount: 4,
            separator: '-',
            capitalize: false,
            includeNumbers: false,
          ),
        ]);

        controller.dispose();
        expect(service.disposed, isTrue);
      },
    );
  });
}
