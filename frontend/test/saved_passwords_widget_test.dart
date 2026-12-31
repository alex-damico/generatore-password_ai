import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/app.dart';
import 'package:frontend/services/password_generator_service.dart';
import 'package:frontend/services/saved_password_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  bool semanticsTreeContains(
    WidgetTester tester,
    bool Function(SemanticsNode node) predicate,
  ) {
    final root = tester.getSemantics(find.byType(Scaffold));
    var found = false;
    void visit(SemanticsNode node) {
      if (found) {
        return;
      }
      if (predicate(node)) {
        found = true;
        return;
      }
      node.visitChildren((child) {
        visit(child);
        return !found;
      });
    }

    visit(root);
    return found;
  }

  testWidgets(
    'Shows navigation labels and validates empty service name / username when saving',
    (WidgetTester tester) async {
      await tester.pumpWidget(const PasswordGeneratorApp());

      expect(find.text('Generatore'), findsOneWidget);
      expect(find.text('Servizi Salvati'), findsOneWidget);
      expect(find.text('Nome Servizio'), findsOneWidget);
      expect(find.text('Username'), findsOneWidget);
      expect(find.text('Note (opzionale)'), findsOneWidget);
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

      await tester.ensureVisible(
        find.widgetWithText(TextField, 'Nome Servizio'),
      );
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
        'notes': null,
      });
      expect(find.text('Password salvata'), findsOneWidget);
    },
  );

  testWidgets(
    'Saves a generated password with optional notes and clears the notes field on success',
    (WidgetTester tester) async {
      Map<String, dynamic>? savedPayload;

      final generatorClient = MockClient((request) async {
        return http.Response(
          jsonEncode({'password': 'Ab1!Cd2@Ef3#Gh4\$'}),
          200,
        );
      });

      final savedClient = MockClient((request) async {
        expect(request.method, 'POST');
        savedPayload = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'id': 2,
            'serviceName': savedPayload!['serviceName'],
            'username': savedPayload!['username'],
            'password': savedPayload!['password'],
            'notes': savedPayload!['notes'],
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

      final serviceField = find.widgetWithText(TextField, 'Nome Servizio');
      final usernameField = find.widgetWithText(TextField, 'Username');
      final notesField = find.widgetWithText(TextField, 'Note (opzionale)');

      await tester.ensureVisible(serviceField);
      await tester.enterText(serviceField, 'GitHub');
      await tester.enterText(usernameField, 'mario.rossi');
      await tester.ensureVisible(notesField);
      await tester.enterText(notesField, '  Account lavoro\nCon 2FA  ');

      await tester.ensureVisible(find.text('Salva Password'));
      await tester.tap(find.text('Salva Password'));
      await tester.pumpAndSettle();

      expect(savedPayload, {
        'serviceName': 'GitHub',
        'username': 'mario.rossi',
        'password': 'Ab1!Cd2@Ef3#Gh4\$',
        'notes': 'Account lavoro\nCon 2FA',
      });
      expect(find.text('Password salvata'), findsOneWidget);
      expect(tester.widget<TextField>(serviceField).controller?.text, isEmpty);
      expect(tester.widget<TextField>(usernameField).controller?.text, isEmpty);
      expect(tester.widget<TextField>(notesField).controller?.text, isEmpty);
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
          return http.Response(jsonEncode(deleteRequested ? [] : [entry]), 200);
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
      expect(find.text('Note'), findsOneWidget);
      expect(find.text('Nessuna nota'), findsOneWidget);
      expect(find.text('Creata il'), findsOneWidget);
      expect(find.text('Mostra password'), findsOneWidget);
      expect(find.text('Copia'), findsOneWidget);
      expect(find.text('Modifica'), findsOneWidget);
      expect(find.text('Elimina'), findsOneWidget);

      // Password is masked by default
      expect(find.text('SuperSecretPassword99!'), findsNothing);
      expect(find.text('••••••••••••'), findsOneWidget);

      // Reveal password
      await tester.ensureVisible(find.text('Mostra password'));
      await tester.pumpAndSettle();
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

      // Dismiss floating SnackBar and ensure Delete button is unobstructed
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Elimina'));
      await tester.pumpAndSettle();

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
          if (request.method == 'GET' &&
              request.url.path == '/saved-passwords') {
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
        expect(
          semanticsTreeContains(
            tester,
            (node) => node.label.contains('Note (opzionale)'),
          ),
          isTrue,
        );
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
        expect(find.bySemanticsLabel('Note'), findsOneWidget);
        expect(find.bySemanticsLabel('Nessuna nota'), findsOneWidget);
        expect(find.bySemanticsLabel('Creata il'), findsOneWidget);
        expect(find.bySemanticsLabel('Mostra password'), findsOneWidget);
        expect(find.bySemanticsLabel('Copia'), findsOneWidget);
        expect(find.bySemanticsLabel('Modifica'), findsOneWidget);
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

  testWidgets(
    'Filters saved services via search field, displays empty search state, and clears search',
    (WidgetTester tester) async {
      final requestedUrls = <Uri>[];
      const entries = [
        {
          'id': 2,
          'serviceName': 'GitHub',
          'username': 'mario.rossi',
          'password': 'GitHubPassword1!',
          'createdAt': '2026-12-06T11:30:00Z',
        },
        {
          'id': 1,
          'serviceName': 'Gmail',
          'username': 'anna.bianchi',
          'password': 'GmailPassword1!',
          'createdAt': '2026-12-06T11:00:00Z',
        },
      ];

      final savedClient = MockClient((request) async {
        requestedUrls.add(request.url);
        if (request.method == 'GET' && request.url.path == '/saved-passwords') {
          final search = request.url.queryParameters['search'];
          if (search == null || search.isEmpty) {
            return http.Response(jsonEncode(entries), 200);
          }
          final normalized = search.toLowerCase();
          final filtered = entries.where((entry) {
            final service = (entry['serviceName'] as String).toLowerCase();
            final username = (entry['username'] as String).toLowerCase();
            return service.contains(normalized) ||
                username.contains(normalized);
          }).toList();
          return http.Response(jsonEncode(filtered), 200);
        }
        return http.Response('[]', 200);
      });

      await tester.pumpWidget(
        PasswordGeneratorApp(
          savedPasswordService: HttpSavedPasswordService(client: savedClient),
        ),
      );

      await tester.tap(find.text('Servizi Salvati'));
      await tester.pumpAndSettle();

      // Search field is visible and clear button is hidden when empty.
      final searchField = find.widgetWithText(TextField, 'Cerca servizio');
      expect(searchField, findsOneWidget);
      expect(find.byTooltip('Pulisci ricerca'), findsNothing);
      expect(find.text('GitHub'), findsOneWidget);
      expect(find.text('Gmail'), findsOneWidget);

      // Typing triggers debounced search after 250ms.
      await tester.enterText(searchField, 'github');
      await tester.pump();
      expect(find.byTooltip('Pulisci ricerca'), findsOneWidget);

      // Not yet fired before debounce completes.
      expect(requestedUrls, hasLength(1));

      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();

      expect(requestedUrls.last.queryParameters['search'], 'github');
      expect(find.text('GitHub'), findsOneWidget);
      expect(find.text('Gmail'), findsNothing);

      // Submitting a non-matching query triggers immediate search and empty search message.
      await tester.enterText(searchField, 'nonexistent');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      expect(requestedUrls.last.queryParameters['search'], 'nonexistent');
      expect(find.text('Nessun risultato trovato'), findsOneWidget);
      expect(find.text('Nessun servizio salvato'), findsNothing);
      expect(searchField, findsOneWidget);

      // Tapping clear resets input, hides clear button, and reloads full list immediately.
      await tester.tap(find.byTooltip('Pulisci ricerca'));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Pulisci ricerca'), findsNothing);
      expect(requestedUrls.last.queryParameters, isEmpty);
      expect(find.text('GitHub'), findsOneWidget);
      expect(find.text('Gmail'), findsOneWidget);
    },
  );

  testWidgets(
    'Exposes search UI labels in the semantics tree for E2E accessibility',
    (WidgetTester tester) async {
      final semanticsHandle = tester.ensureSemantics();
      try {
        final savedClient = MockClient((request) async {
          return http.Response('[]', 200);
        });

        await tester.pumpWidget(
          PasswordGeneratorApp(
            savedPasswordService: HttpSavedPasswordService(client: savedClient),
          ),
        );

        await tester.tap(find.text('Servizi Salvati'));
        await tester.pumpAndSettle();

        final searchField = find.widgetWithText(TextField, 'Cerca servizio');
        expect(searchField, findsOneWidget);
        expect(
          tester.widget<TextField>(searchField).decoration?.labelText,
          'Cerca servizio',
        );
        expect(
          semanticsTreeContains(
            tester,
            (node) =>
                node.label.contains('Cerca servizio') ||
                node.hint.contains('Cerca servizio'),
          ),
          isTrue,
        );
        expect(
          find.bySemanticsLabel('Nessun servizio salvato'),
          findsOneWidget,
        );
        expect(find.byTooltip('Pulisci ricerca'), findsNothing);

        await tester.enterText(searchField, 'missing');
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pumpAndSettle();

        expect(find.byTooltip('Pulisci ricerca'), findsOneWidget);
        expect(
          semanticsTreeContains(
            tester,
            (node) =>
                node.tooltip == 'Pulisci ricerca' ||
                node.label == 'Pulisci ricerca',
          ),
          isTrue,
        );
        expect(
          find.bySemanticsLabel('Nessun risultato trovato'),
          findsOneWidget,
        );
      } finally {
        semanticsHandle.dispose();
      }
    },
  );

  testWidgets(
    'Edits a saved service: validates empty inputs, supports cancel, saves via PUT, shows SnackBar and updated values',
    (WidgetTester tester) async {
      Map<String, dynamic>? putPayload;
      var putCount = 0;

      var storedEntry = <String, dynamic>{
        'id': 10,
        'serviceName': 'GitHub',
        'username': 'mario.rossi',
        'password': 'OldPassword1!',
        'createdAt': '2026-12-06T11:00:00Z',
      };

      final savedClient = MockClient((request) async {
        if (request.method == 'GET' && request.url.path == '/saved-passwords') {
          return http.Response(jsonEncode([storedEntry]), 200);
        }
        if (request.method == 'GET' &&
            request.url.path == '/saved-passwords/10') {
          return http.Response(jsonEncode(storedEntry), 200);
        }
        if (request.method == 'PUT' &&
            request.url.path == '/saved-passwords/10') {
          putCount++;
          putPayload = jsonDecode(request.body) as Map<String, dynamic>;
          storedEntry = {
            ...storedEntry,
            'serviceName': putPayload!['serviceName'],
            'username': putPayload!['username'],
            'password': putPayload!['password'],
            'notes': putPayload!['notes'],
          };
          return http.Response(jsonEncode(storedEntry), 200);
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

      // Open detail card
      await tester.tap(find.text('GitHub'));
      await tester.pumpAndSettle();

      expect(find.text('Modifica'), findsOneWidget);

      // Enter edit mode
      await tester.ensureVisible(find.text('Modifica'));
      await tester.tap(find.text('Modifica'));
      await tester.pumpAndSettle();

      final serviceField = find.widgetWithText(TextField, 'Nome Servizio');
      final usernameField = find.widgetWithText(TextField, 'Username');
      final passwordField = find.widgetWithText(TextField, 'Password');
      final notesField = find.widgetWithText(TextField, 'Note (opzionale)');

      expect(serviceField, findsOneWidget);
      expect(usernameField, findsOneWidget);
      expect(passwordField, findsOneWidget);
      expect(notesField, findsOneWidget);
      expect(find.text('Salva modifiche'), findsOneWidget);
      expect(find.text('Annulla'), findsOneWidget);

      // Fields are pre-filled with current values (notes empty when null)
      expect(tester.widget<TextField>(serviceField).controller?.text, 'GitHub');
      expect(
        tester.widget<TextField>(usernameField).controller?.text,
        'mario.rossi',
      );
      expect(
        tester.widget<TextField>(passwordField).controller?.text,
        'OldPassword1!',
      );
      expect(tester.widget<TextField>(notesField).controller?.text, isEmpty);

      // Client-side validation when a required field is cleared
      await tester.enterText(serviceField, '   ');
      await tester.ensureVisible(find.text('Salva modifiche'));
      await tester.tap(find.text('Salva modifiche'));
      await tester.pumpAndSettle();

      expect(
        find.text('Inserisci nome servizio, username e password'),
        findsOneWidget,
      );
      expect(putCount, 0);

      // Cancel exits edit mode and leaves original values unchanged
      await tester.ensureVisible(find.text('Annulla'));
      await tester.tap(find.text('Annulla'));
      await tester.pumpAndSettle();

      expect(find.text('Modifica'), findsOneWidget);
      expect(find.text('Salva modifiche'), findsNothing);
      expect(find.text('GitHub'), findsNWidgets(2));
      expect(find.text('mario.rossi'), findsNWidgets(2));

      // Re-open edit mode and save updated values
      await tester.ensureVisible(find.text('Modifica'));
      await tester.tap(find.text('Modifica'));
      await tester.pumpAndSettle();

      await tester.enterText(serviceField, 'GitHub Enterprise');
      await tester.enterText(usernameField, 'mario.updated');
      await tester.enterText(passwordField, 'NewSecretPassword99!');
      await tester.ensureVisible(notesField);
      await tester.enterText(notesField, 'Account aziendale');

      await tester.ensureVisible(find.text('Salva modifiche'));
      await tester.tap(find.text('Salva modifiche'));
      await tester.pumpAndSettle();

      expect(putCount, 1);
      expect(putPayload, {
        'serviceName': 'GitHub Enterprise',
        'username': 'mario.updated',
        'password': 'NewSecretPassword99!',
        'notes': 'Account aziendale',
      });
      expect(find.text('Servizio aggiornato'), findsOneWidget);

      // Card stays expanded in view mode showing updated values and notes
      expect(find.text('Modifica'), findsOneWidget);
      expect(find.text('Salva modifiche'), findsNothing);
      expect(find.text('GitHub Enterprise'), findsNWidgets(2));
      expect(find.text('mario.updated'), findsNWidgets(2));
      expect(find.text('Account aziendale'), findsOneWidget);
      expect(find.text('Nessuna nota'), findsNothing);
      expect(find.text('NewSecretPassword99!'), findsNothing);

      // Dismiss SnackBar and clear notes via edit mode
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Modifica'));
      await tester.tap(find.text('Modifica'));
      await tester.pumpAndSettle();

      expect(
        tester.widget<TextField>(notesField).controller?.text,
        'Account aziendale',
      );
      await tester.ensureVisible(notesField);
      await tester.enterText(notesField, '   ');
      await tester.ensureVisible(find.text('Salva modifiche'));
      await tester.tap(find.text('Salva modifiche'));
      await tester.pumpAndSettle();

      expect(putCount, 2);
      expect(putPayload, {
        'serviceName': 'GitHub Enterprise',
        'username': 'mario.updated',
        'password': 'NewSecretPassword99!',
        'notes': null,
      });
      expect(find.text('Account aziendale'), findsNothing);
      expect(find.text('Nessuna nota'), findsOneWidget);

      // Dismiss SnackBar and reveal password to verify updated password
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Mostra password'));
      await tester.tap(find.text('Mostra password'));
      await tester.pumpAndSettle();

      expect(find.text('NewSecretPassword99!'), findsOneWidget);
    },
  );

  testWidgets('Keeps edit mode open and displays API error when PUT fails', (
    WidgetTester tester,
  ) async {
    const entry = {
      'id': 11,
      'serviceName': 'GitLab',
      'username': 'anna.bianchi',
      'password': 'InitialPassword1!',
      'createdAt': '2026-12-06T11:00:00Z',
    };

    final savedClient = MockClient((request) async {
      if (request.method == 'GET' && request.url.path == '/saved-passwords') {
        return http.Response(jsonEncode([entry]), 200);
      }
      if (request.method == 'GET' &&
          request.url.path == '/saved-passwords/11') {
        return http.Response(jsonEncode(entry), 200);
      }
      if (request.method == 'PUT' &&
          request.url.path == '/saved-passwords/11') {
        return http.Response(
          jsonEncode({'error': 'Service name exceeds 100 characters.'}),
          400,
        );
      }
      return http.Response('[]', 200);
    });

    await tester.pumpWidget(
      PasswordGeneratorApp(
        savedPasswordService: HttpSavedPasswordService(client: savedClient),
      ),
    );

    await tester.tap(find.text('Servizi Salvati'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('GitLab'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Modifica'));
    await tester.tap(find.text('Modifica'));
    await tester.pumpAndSettle();

    final serviceField = find.widgetWithText(TextField, 'Nome Servizio');
    await tester.enterText(serviceField, 'GitLab Edited');

    await tester.ensureVisible(find.text('Salva modifiche'));
    await tester.tap(find.text('Salva modifiche'));
    await tester.pumpAndSettle();

    // Error message is displayed and user's draft edits remain intact
    expect(find.text('Service name exceeds 100 characters.'), findsOneWidget);
    expect(find.text('Salva modifiche'), findsOneWidget);
    expect(
      tester.widget<TextField>(serviceField).controller?.text,
      'GitLab Edited',
    );
  });

  testWidgets(
    'Exposes edit mode labels in the semantics tree for E2E accessibility',
    (WidgetTester tester) async {
      final semanticsHandle = tester.ensureSemantics();
      try {
        const entry = {
          'id': 12,
          'serviceName': 'Bitbucket',
          'username': 'luca.verdi',
          'password': 'BitbucketPassword1!',
          'createdAt': '2026-12-06T11:00:00Z',
        };

        final savedClient = MockClient((request) async {
          if (request.method == 'GET' &&
              request.url.path == '/saved-passwords') {
            return http.Response(jsonEncode([entry]), 200);
          }
          if (request.method == 'GET' &&
              request.url.path == '/saved-passwords/12') {
            return http.Response(jsonEncode(entry), 200);
          }
          return http.Response('[]', 200);
        });

        await tester.pumpWidget(
          PasswordGeneratorApp(
            savedPasswordService: HttpSavedPasswordService(client: savedClient),
          ),
        );

        await tester.tap(find.text('Servizi Salvati'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Bitbucket'));
        await tester.pumpAndSettle();

        expect(find.bySemanticsLabel('Modifica'), findsOneWidget);

        await tester.ensureVisible(find.text('Modifica'));
        await tester.tap(find.text('Modifica'));
        await tester.pumpAndSettle();

        expect(
          semanticsTreeContains(
            tester,
            (node) => node.label.contains('Nome Servizio'),
          ),
          isTrue,
        );
        expect(
          semanticsTreeContains(
            tester,
            (node) => node.label.contains('Username'),
          ),
          isTrue,
        );
        expect(
          semanticsTreeContains(
            tester,
            (node) => node.label.contains('Password'),
          ),
          isTrue,
        );
        expect(
          semanticsTreeContains(
            tester,
            (node) => node.label.contains('Note (opzionale)'),
          ),
          isTrue,
        );
        expect(find.bySemanticsLabel('Salva modifiche'), findsOneWidget);
        expect(find.bySemanticsLabel('Annulla'), findsOneWidget);
      } finally {
        semanticsHandle.dispose();
      }
    },
  );

  testWidgets(
    'Displays populated notes in detail view and exposes Note label and value in semantics',
    (WidgetTester tester) async {
      final semanticsHandle = tester.ensureSemantics();
      try {
        const entry = {
          'id': 15,
          'serviceName': 'AWS Console',
          'username': 'ops@example.com',
          'password': 'AwsSecretPassword1!',
          'notes': 'Account produzione\nRichiede token hardware',
          'createdAt': '2026-12-06T11:00:00Z',
        };

        final savedClient = MockClient((request) async {
          if (request.method == 'GET' &&
              request.url.path == '/saved-passwords') {
            return http.Response(jsonEncode([entry]), 200);
          }
          if (request.method == 'GET' &&
              request.url.path == '/saved-passwords/15') {
            return http.Response(jsonEncode(entry), 200);
          }
          return http.Response('[]', 200);
        });

        await tester.pumpWidget(
          PasswordGeneratorApp(
            savedPasswordService: HttpSavedPasswordService(client: savedClient),
          ),
        );

        await tester.tap(find.text('Servizi Salvati'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('AWS Console'));
        await tester.pumpAndSettle();

        expect(find.bySemanticsLabel('Note'), findsOneWidget);
        expect(
          find.bySemanticsLabel('Account produzione\nRichiede token hardware'),
          findsOneWidget,
        );
        expect(find.text('Nessuna nota'), findsNothing);
      } finally {
        semanticsHandle.dispose();
      }
    },
  );
}
