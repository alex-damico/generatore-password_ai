import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/core/utils/date_formatter.dart';
import 'package:frontend/models/saved_password.dart';

void main() {
  group('SavedPassword model', () {
    test('parses valid saved password JSON payload', () {
      final entry = SavedPassword.fromJson({
        'id': 1,
        'serviceName': 'GitHub',
        'username': 'mario.rossi',
        'password': 'Ab1!Cd2@Ef3#Gh4\$',
        'createdAt': '2026-12-06T11:00:00Z',
      });

      expect(entry.id, 1);
      expect(entry.serviceName, 'GitHub');
      expect(entry.username, 'mario.rossi');
      expect(entry.password, 'Ab1!Cd2@Ef3#Gh4\$');
      expect(entry.createdAt, '2026-12-06T11:00:00Z');
    });

    test('throws FormatException on missing or invalid fields', () {
      expect(
        () => SavedPassword.fromJson(<String, dynamic>{}),
        throwsFormatException,
      );
      expect(
        () => SavedPassword.fromJson({
          'id': '1',
          'serviceName': 'GitHub',
          'username': 'mario.rossi',
          'password': 'secret',
          'createdAt': '2026-12-06T11:00:00Z',
        }),
        throwsFormatException,
      );
      expect(
        () => SavedPassword.fromJson({
          'id': 1,
          'serviceName': '   ',
          'username': 'mario.rossi',
          'password': 'secret',
          'createdAt': '2026-12-06T11:00:00Z',
        }),
        throwsFormatException,
      );
    });
  });

  group('SavePasswordRequest serialization', () {
    test('serializes to expected JSON payload', () {
      const request = SavePasswordRequest(
        serviceName: 'GitHub',
        username: 'mario.rossi',
        password: 'treno-nuvola-lampada-fiume',
      );

      expect(request.toJson(), {
        'serviceName': 'GitHub',
        'username': 'mario.rossi',
        'password': 'treno-nuvola-lampada-fiume',
      });
    });
  });

  group('formatCreatedAt', () {
    test('formats valid ISO timestamp to dd/MM/yyyy HH:mm', () {
      final formatted = formatCreatedAt('2026-12-06T11:05:00Z');
      expect(formatted, matches(RegExp(r'^\d{2}/\d{2}/\d{4} \d{2}:\d{2}$')));
    });

    test('returns raw value when timestamp is invalid', () {
      expect(formatCreatedAt('invalid-date'), 'invalid-date');
    });
  });
}
