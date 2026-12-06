import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/app.dart';
import 'package:frontend/services/password_generator_service.dart';
import 'package:frontend/services/saved_password_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets(
    'Shows navigation labels and validates empty service name / username when saving',
    (WidgetTester tester) async {
      await tester.pumpWidget(const PasswordGeneratorApp());

      expect(find.text('Generatore'), findsOneWidget);
      expect(find.text('Servizi Salvati'), findsOneWidget);
      expect(find.text('Nome Servizio'), findsOneWidget);
      expect(find.text('Username'), findsOneWidget);
      expect(find.text('Salva Password'), findsOneWidget);

      await tester.ensureVisible(find.text('Salva Password'));
      await tester.tap(find.text('Salva Password'));
      await tester.pumpAndSettle();

      expect(find.text('Inserisci nome servizio e username'), findsOneWidget);
    },
  );

  testWidgets(
    'Generates a password, saves it via POST /saved-passwords, and displays confirmation',
    (WidgetTester tester) async {
      Map<String, dynamic>? savedPayload;

      final generatorClient = MockClient((request) async {
        expect(request.url.path, '/genera-password');
        return http.Response(
          jsonEncode({'password': 'Ab1!Cd2@Ef3#Gh4\$'}),
          200,
        );
      });

      final savedClient = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.toString(), 'http://localhost:5000/saved-passwords');
        savedPayload = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'id': 1,
            'serviceName': savedPayload!['serviceName'],
            'username': savedPayload!['username'],
            'password': savedPayload!['password'],
            'createdAt': '2026-12-06T11:00:00Z',
          }),
          201,
        );
      });

      await tester.pumpWidget(
        PasswordGeneratorApp(
          service: HttpPasswordGeneratorService(client: generatorClient),
          savedPasswordService: HttpSavedPasswordService(client: savedClient),
        ),
      );

      await tester.tap(find.text('Genera Password'));
      await tester.pumpAndSettle();
      expect(find.text('Ab1!Cd2@Ef3#Gh4\$'), findsOneWidget);

      await tester.ensureVisible(find.widgetWithText(TextField, 'Nome Servizio'));
      await tester.enterText(
        find.widgetWithText(TextField, 'Nome Servizio'),
        'GitHub',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Username'),
        'mario.rossi',
      );

      await tester.ensureVisible(find.text('Salva Password'));
      await tester.tap(find.text('Salva Password'));
      await tester.pumpAndSettle();

      expect(savedPayload, {
        'serviceName': 'GitHub',
        'username': 'mario.rossi',
        'password': 'Ab1!Cd2@Ef3#Gh4\$',
      });
      expect(find.text('Password salvata'), findsOneWidget);
    },
  );

  testWidgets(
    'Navigates to Servizi Salvati, displays empty state when backend returns empty array',
    (WidgetTester tester) async {
      final savedClient = MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.toString(), 'http://localhost:5000/saved-passwords');
        return http.Response('[]', 200);
      });

      await tester.pumpWidget(
        PasswordGeneratorApp(
          savedPasswordService: HttpSavedPasswordService(client: savedClient),
        ),
      );

      await tester.tap(find.text('Servizi Salvati'));
      await tester.pumpAndSettle();

      expect(find.text('Nessun servizio salvato'), findsOneWidget);
    },
  );

  testWidgets(
    'Loads saved services, opens detail via GET /saved-passwords/{id}, toggles visibility, copies, and deletes',
    (WidgetTester tester) async {
      String? copiedText;
      var detailRequested = false;
      var deleteRequested = false;

      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (MethodCall methodCall) async {
          if (methodCall.method == 'Clipboard.setData') {
            final arguments = methodCall.arguments as Map<dynamic, dynamic>;
            copiedText = arguments['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
      });

      const entry = {
        'id': 10,
        'serviceName': 'GitHub',
        'username': 'mario.rossi',
        'password': 'SuperSecretPassword99!',
        'createdAt': '2026-12-06T11:00:00Z',
      };

      final savedClient = MockClient((request) async {
        if (request.method == 'GET' && request.url.path == '/saved-passwords') {
          return http.Response(
            jsonEncode(deleteRequested ? [] : [entry]),
            200,
          );
        }
        if (request.method == 'GET' &&
            request.url.path == '/saved-passwords/10') {
          detailRequested = true;
          return http.Response(jsonEncode(entry), 200);
        }
        if (request.method == 'DELETE' &&
            request.url.path == '/saved-passwords/10') {
          deleteRequested = true;
          return http.Response('', 204);
        }
        return http.Response(jsonEncode({'error': 'Unexpected request'}), 500);
      });

      await tester.pumpWidget(
        PasswordGeneratorApp(
          savedPasswordService: HttpSavedPasswordService(client: savedClient),
        ),
      );

      await tester.tap(find.text('Servizi Salvati'));
      await tester.pumpAndSettle();

      expect(find.text('GitHub'), findsOneWidget);
      expect(find.text('mario.rossi'), findsOneWidget);
      expect(find.text('SuperSecretPassword99!'), findsNothing);

      // Tap service to open detail via GET /saved-passwords/10
      await tester.tap(find.text('GitHub'));
      await tester.pumpAndSettle();

      expect(detailRequested, isTrue);
      expect(find.text('Nome Servizio'), findsOneWidget);
      expect(find.text('Username'), findsOneWidget);
      expect(find.text('Password'), findsOneWidget);
      expect(find.text('Creata il'), findsOneWidget);
      expect(find.text('Mostra password'), findsOneWidget);
      expect(find.text('Copia'), findsOneWidget);
      expect(find.text('Elimina'), findsOneWidget);

      // Password is masked by default
      expect(find.text('SuperSecretPassword99!'), findsNothing);
      expect(find.text('••••••••••••'), findsOneWidget);

      // Reveal password
      await tester.tap(find.text('Mostra password'));
      await tester.pumpAndSettle();

      expect(find.text('SuperSecretPassword99!'), findsOneWidget);
      expect(find.text('Nascondi password'), findsOneWidget);

      // Hide password again
      await tester.tap(find.text('Nascondi password'));
      await tester.pumpAndSettle();

      expect(find.text('SuperSecretPassword99!'), findsNothing);
      expect(find.text('Mostra password'), findsOneWidget);

      // Copy password
      await tester.tap(find.text('Copia'));
      await tester.pumpAndSettle();

      expect(copiedText, 'SuperSecretPassword99!');
      expect(find.text('Password copiata negli appunti!'), findsOneWidget);

      // Delete service
      await tester.tap(find.text('Elimina'));
      await tester.pumpAndSettle();

      expect(deleteRequested, isTrue);
      expect(find.text('Nessun servizio salvato'), findsOneWidget);
    },
  );

  testWidgets(
    'Exposes all required UI labels in the semantics tree for E2E accessibility',
    (WidgetTester tester) async {
      final semanticsHandle = tester.ensureSemantics();
      try {
        const entry = {
          'id': 3,
          'serviceName': 'GitLab',
          'username': 'anna.bianchi',
          'password': 'VisibleOnlyWhenRevealed1!',
          'createdAt': '2026-12-06T11:00:00Z',
        };

        final savedClient = MockClient((request) async {
          if (request.method == 'GET' && request.url.path == '/saved-passwords') {
            return http.Response(jsonEncode([entry]), 200);
          }
          if (request.method == 'GET' &&
              request.url.path == '/saved-passwords/3') {
            return http.Response(jsonEncode(entry), 200);
          }
          return http.Response('[]', 200);
        });

        await tester.pumpWidget(
          PasswordGeneratorApp(
            savedPasswordService: HttpSavedPasswordService(client: savedClient),
          ),
        );

        // Navigation & generator save section semantics
        expect(find.bySemanticsLabel('Generatore'), findsOneWidget);
        expect(find.bySemanticsLabel('Servizi Salvati'), findsOneWidget);
        expect(find.bySemanticsLabel('Salva Password'), findsOneWidget);

        // Navigate to Servizi Salvati and open detail
        await tester.tap(find.text('Servizi Salvati'));
        await tester.pumpAndSettle();

        // Heading and navigation destination both carry the label, while service row is clickable
        expect(find.text('Servizi Salvati'), findsNWidgets(2));
        await tester.tap(find.text('GitLab'));
        await tester.pumpAndSettle();

        expect(find.bySemanticsLabel('Nome Servizio'), findsOneWidget);
        expect(find.bySemanticsLabel('Username'), findsOneWidget);
        expect(find.bySemanticsLabel('Password'), findsOneWidget);
        expect(find.bySemanticsLabel('Creata il'), findsOneWidget);
        expect(find.bySemanticsLabel('Mostra password'), findsOneWidget);
        expect(find.bySemanticsLabel('Copia'), findsOneWidget);
        expect(find.bySemanticsLabel('Elimina'), findsOneWidget);
        expect(
          find.bySemanticsLabel('VisibleOnlyWhenRevealed1!'),
          findsNothing,
        );

        await tester.tap(find.text('Mostra password'));
        await tester.pumpAndSettle();

        expect(
          find.bySemanticsLabel('VisibleOnlyWhenRevealed1!'),
          findsOneWidget,
        );
        expect(find.bySemanticsLabel('Nascondi password'), findsOneWidget);
      } finally {
        semanticsHandle.dispose();
      }
    },
  );
}
