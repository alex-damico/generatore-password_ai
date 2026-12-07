import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/core/constants/app_strings.dart';
import 'package:frontend/models/saved_password.dart';
import 'package:frontend/services/saved_password_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const sampleItemJson = {
    'id': 1,
    'serviceName': 'GitHub',
    'username': 'mario.rossi',
    'password': 'Ab1!Cd2@Ef3#Gh4\$',
    'createdAt': '2026-12-06T11:00:00Z',
  };

  group('HttpSavedPasswordService', () {
    test('fetchAll returns parsed list on HTTP 200', () async {
      final client = MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.toString(), 'http://localhost:5000/saved-passwords');
        return http.Response(jsonEncode([sampleItemJson]), 200);
      });

      final service = HttpSavedPasswordService(client: client);
      final items = await service.fetchAll();

      expect(items, hasLength(1));
      expect(items.first.id, 1);
      expect(items.first.serviceName, 'GitHub');
      expect(items.first.username, 'mario.rossi');
    });

    test('fetchAll throws invalid response error on malformed JSON', () async {
      final client = MockClient((_) async => http.Response('not-json', 200));
      final service = HttpSavedPasswordService(client: client);

      await expectLater(
        service.fetchAll,
        throwsA(
          isA<SavedPasswordException>().having(
            (e) => e.message,
            'message',
            AppStrings.invalidResponseError,
          ),
        ),
      );
    });

    test('fetchById returns detail on HTTP 200', () async {
      final client = MockClient((request) async {
        expect(request.method, 'GET');
        expect(
          request.url.toString(),
          'http://localhost:5000/saved-passwords/42',
        );
        return http.Response(jsonEncode({...sampleItemJson, 'id': 42}), 200);
      });

      final service = HttpSavedPasswordService(client: client);
      final detail = await service.fetchById(42);

      expect(detail.id, 42);
      expect(detail.serviceName, 'GitHub');
    });

    test('fetchById surfaces backend error message on HTTP 404', () async {
      final client = MockClient((_) async {
        return http.Response(
          jsonEncode({'error': 'Saved password not found.'}),
          404,
        );
      });

      final service = HttpSavedPasswordService(client: client);

      await expectLater(
        () => service.fetchById(99),
        throwsA(
          isA<SavedPasswordException>()
              .having((e) => e.statusCode, 'statusCode', 404)
              .having((e) => e.message, 'message', 'Saved password not found.'),
        ),
      );
    });

    test(
      'save sends POST payload and returns created item on HTTP 201',
      () async {
        const requestPayload = SavePasswordRequest(
          serviceName: 'GitHub',
          username: 'mario.rossi',
          password: 'Ab1!Cd2@Ef3#Gh4\$',
        );

        final client = MockClient((request) async {
          expect(request.method, 'POST');
          expect(
            request.url.toString(),
            'http://localhost:5000/saved-passwords',
          );
          expect(
            request.headers['Content-Type'],
            startsWith('application/json'),
          );
          expect(jsonDecode(request.body), requestPayload.toJson());
          return http.Response(jsonEncode(sampleItemJson), 201);
        });

        final service = HttpSavedPasswordService(client: client);
        final created = await service.save(requestPayload);

        expect(created.id, 1);
        expect(created.serviceName, 'GitHub');
      },
    );

    test('save surfaces backend 400 validation error', () async {
      final client = MockClient((_) async {
        return http.Response(
          jsonEncode({'error': 'Service name exceeds 100 characters.'}),
          400,
        );
      });

      final service = HttpSavedPasswordService(client: client);

      await expectLater(
        () => service.save(
          const SavePasswordRequest(
            serviceName: 'GitHub',
            username: 'mario.rossi',
            password: 'secret',
          ),
        ),
        throwsA(
          isA<SavedPasswordException>()
              .having((e) => e.statusCode, 'statusCode', 400)
              .having(
                (e) => e.message,
                'message',
                'Service name exceeds 100 characters.',
              ),
        ),
      );
    });

    test('delete completes on HTTP 204', () async {
      final client = MockClient((request) async {
        expect(request.method, 'DELETE');
        expect(
          request.url.toString(),
          'http://localhost:5000/saved-passwords/7',
        );
        return http.Response('', 204);
      });

      final service = HttpSavedPasswordService(client: client);
      await expectLater(service.delete(7), completes);
    });

    test('delete throws on HTTP 404', () async {
      final client = MockClient((_) async {
        return http.Response(jsonEncode({'error': 'Not found'}), 404);
      });

      final service = HttpSavedPasswordService(client: client);

      await expectLater(
        () => service.delete(7),
        throwsA(
          isA<SavedPasswordException>()
              .having((e) => e.statusCode, 'statusCode', 404)
              .having((e) => e.message, 'message', 'Not found'),
        ),
      );
    });

    test('throws network error on client exception', () async {
      final client = MockClient((_) async {
        throw http.ClientException('Connection refused');
      });
      final service = HttpSavedPasswordService(client: client);

      await expectLater(
        service.fetchAll,
        throwsA(
          isA<SavedPasswordException>().having(
            (e) => e.message,
            'message',
            AppStrings.networkError,
          ),
        ),
      );
    });

    test('throws timeout error when request exceeds timeout', () async {
      final client = MockClient((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 80));
        return http.Response('[]', 200);
      });

      final service = HttpSavedPasswordService(
        client: client,
        timeout: const Duration(milliseconds: 10),
      );

      await expectLater(
        service.fetchAll,
        throwsA(
          isA<SavedPasswordException>().having(
            (e) => e.message,
            'message',
            AppStrings.timeoutError,
          ),
        ),
      );
    });
  });
}
