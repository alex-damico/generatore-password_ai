import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/core/utils/date_formatter.dart';
import 'package:frontend/models/saved_password.dart';

void main() {
  group('SavedPassword model', () {
    test('parses valid saved password JSON payload with notes', () {
      final entry = SavedPassword.fromJson({
        'id': 1,
        'serviceName': 'GitHub',
        'username': 'mario.rossi',
        'password': 'Ab1!Cd2@Ef3#Gh4\$',
        'notes': 'Account lavoro\n2FA attiva',
        'createdAt': '2026-12-06T11:00:00Z',
      });

      expect(entry.id, 1);
      expect(entry.serviceName, 'GitHub');
      expect(entry.username, 'mario.rossi');
      expect(entry.password, 'Ab1!Cd2@Ef3#Gh4\$');
      expect(entry.notes, 'Account lavoro\n2FA attiva');
      expect(entry.createdAt, '2026-12-06T11:00:00Z');
    });

    test('parses omitted, null, or whitespace-only notes as null', () {
      final omitted = SavedPassword.fromJson({
        'id': 1,
        'serviceName': 'GitHub',
        'username': 'mario.rossi',
        'password': 'Ab1!Cd2@Ef3#Gh4\$',
        'createdAt': '2026-12-06T11:00:00Z',
      });
      final explicitNull = SavedPassword.fromJson({
        'id': 2,
        'serviceName': 'GitHub',
        'username': 'mario.rossi',
        'password': 'Ab1!Cd2@Ef3#Gh4\$',
        'notes': null,
        'createdAt': '2026-12-06T11:00:00Z',
      });
      final whitespace = SavedPassword.fromJson({
        'id': 3,
        'serviceName': 'GitHub',
        'username': 'mario.rossi',
        'password': 'Ab1!Cd2@Ef3#Gh4\$',
        'notes': '   \n\t  ',
        'createdAt': '2026-12-06T11:00:00Z',
      });

      expect(omitted.notes, isNull);
      expect(explicitNull.notes, isNull);
      expect(whitespace.notes, isNull);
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
      expect(
        () => SavedPassword.fromJson({
          'id': 1,
          'serviceName': 'GitHub',
          'username': 'mario.rossi',
          'password': 'secret',
          'notes': 123,
          'createdAt': '2026-12-06T11:00:00Z',
        }),
        throwsFormatException,
      );
    });
  });

  group('SavePasswordRequest serialization', () {
    test('serializes null notes when omitted or whitespace-only', () {
      const omitted = SavePasswordRequest(
        serviceName: 'GitHub',
        username: 'mario.rossi',
        password: 'treno-nuvola-lampada-fiume',
      );
      const whitespace = SavePasswordRequest(
        serviceName: 'GitHub',
        username: 'mario.rossi',
        password: 'treno-nuvola-lampada-fiume',
        notes: '   ',
      );

      expect(omitted.toJson(), {
        'serviceName': 'GitHub',
        'username': 'mario.rossi',
        'password': 'treno-nuvola-lampada-fiume',
        'notes': null,
      });
      expect(whitespace.toJson(), {
        'serviceName': 'GitHub',
        'username': 'mario.rossi',
        'password': 'treno-nuvola-lampada-fiume',
        'notes': null,
      });
    });

    test('serializes trimmed non-empty notes', () {
      const request = SavePasswordRequest(
        serviceName: 'GitHub',
        username: 'mario.rossi',
        password: 'treno-nuvola-lampada-fiume',
        notes: '  Account lavoro  ',
      );

      expect(request.toJson(), {
        'serviceName': 'GitHub',
        'username': 'mario.rossi',
        'password': 'treno-nuvola-lampada-fiume',
        'notes': 'Account lavoro',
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
