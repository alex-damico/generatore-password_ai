import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/core/constants/app_strings.dart';
import 'package:frontend/models/generation_request.dart';
import 'package:frontend/models/generation_response.dart';
import 'package:frontend/services/password_generator_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const sampleRequest = PasswordGenerationRequest(
    length: 16,
    includeNumbers: true,
    includeSymbols: true,
  );

  group('HttpPasswordGeneratorService', () {
    test('returns generated password on HTTP 200', () async {
      final client = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.headers['Content-Type'], startsWith('application/json'));
        expect(jsonDecode(request.body), sampleRequest.toJson());

        return http.Response(
          jsonEncode({'password': 'Ab1!Cd2@Ef3#Gh4\$'}),
          200,
        );
      });

      final service = HttpPasswordGeneratorService(client: client);
      final result = await service.generate(sampleRequest);

      expect(result, 'Ab1!Cd2@Ef3#Gh4\$');
    });

    test('surfaces backend validation error message on HTTP 400', () async {
      final client = MockClient((_) async {
        return http.Response(
          jsonEncode({'error': 'Word count must be between 2 and 20.'}),
          400,
        );
      });

      final service = HttpPasswordGeneratorService(client: client);

      await expectLater(
        () => service.generate(sampleRequest),
        throwsA(
          isA<PasswordGenerationException>()
              .having((e) => e.statusCode, 'statusCode', 400)
              .having(
                (e) => e.message,
                'message',
                'Word count must be between 2 and 20.',
              ),
        ),
      );
    });

    test(
      'falls back to status code message when error body is not JSON',
      () async {
        final client = MockClient(
          (_) async => http.Response('Internal error', 500),
        );
        final service = HttpPasswordGeneratorService(client: client);

        await expectLater(
          () => service.generate(sampleRequest),
          throwsA(
            isA<PasswordGenerationException>()
                .having((e) => e.statusCode, 'statusCode', 500)
                .having(
                  (e) => e.message,
                  'message',
                  AppStrings.serverError(500),
                ),
          ),
        );
      },
    );

    test('throws invalid response error on malformed 200 payload', () async {
      final client = MockClient((_) async => http.Response('not-json', 200));
      final service = HttpPasswordGeneratorService(client: client);

      await expectLater(
        () => service.generate(sampleRequest),
        throwsA(
          isA<PasswordGenerationException>().having(
            (e) => e.message,
            'message',
            AppStrings.invalidResponseError,
          ),
        ),
      );
    });

    test('throws network error on HTTP client failure', () async {
      final client = MockClient((_) async {
        throw http.ClientException('Connection refused');
      });
      final service = HttpPasswordGeneratorService(client: client);

      await expectLater(
        () => service.generate(sampleRequest),
        throwsA(
          isA<PasswordGenerationException>().having(
            (e) => e.message,
            'message',
            AppStrings.networkError,
          ),
        ),
      );
    });

    test(
      'throws timeout error when request exceeds timeout duration',
      () async {
        final client = MockClient((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 80));
          return http.Response(jsonEncode({'password': 'late'}), 200);
        });

        final service = HttpPasswordGeneratorService(
          client: client,
          timeout: const Duration(milliseconds: 10),
        );

        await expectLater(
          () => service.generate(sampleRequest),
          throwsA(
            isA<PasswordGenerationException>().having(
              (e) => e.message,
              'message',
              AppStrings.timeoutError,
            ),
          ),
        );
      },
    );
  });
}
