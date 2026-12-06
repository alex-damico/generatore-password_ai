import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/app.dart';
import 'package:frontend/services/password_generator_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets(
    'Verifies presence of required UI labels in password and passphrase modes',
    (WidgetTester tester) async {
      await tester.pumpWidget(const PasswordGeneratorApp());

      // Default password mode labels
      expect(find.text('Password'), findsOneWidget);
      expect(find.text('Passphrase'), findsOneWidget);
      expect(find.text('Lunghezza'), findsOneWidget);
      expect(find.text('Includi Numeri'), findsOneWidget);
      expect(find.text('Includi Simboli'), findsOneWidget);
      expect(find.text('Genera Password'), findsOneWidget);

      // Switch to passphrase mode
      await tester.tap(find.text('Passphrase'));
      await tester.pumpAndSettle();

      expect(find.text('Numero di Parole'), findsOneWidget);
      expect(find.text('Separatore'), findsOneWidget);
      expect(find.text('Iniziali Maiuscole'), findsOneWidget);
      expect(find.text('Includi Numeri'), findsOneWidget);
      expect(find.text('Genera Password'), findsOneWidget);
      expect(find.text('Lunghezza'), findsNothing);
      expect(find.text('Includi Simboli'), findsNothing);
    },
  );

  testWidgets(
    'Sends password payload, displays password, and copies to clipboard',
    (WidgetTester tester) async {
      Map<String, dynamic>? capturedBody;
      String? copiedText;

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

      final mockClient = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.toString(), 'http://localhost:5000/genera-password');
        capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({'password': 'Ab1!Cd2@Ef3#Gh4\$'}),
          200,
        );
      });

      await tester.pumpWidget(
        PasswordGeneratorApp(
          service: HttpPasswordGeneratorService(client: mockClient),
        ),
      );

      await tester.tap(find.text('Genera Password'));
      await tester.pumpAndSettle();

      expect(capturedBody, {
        'mode': 'password',
        'length': 16,
        'number': true,
        'symbol': true,
      });
      expect(find.text('Ab1!Cd2@Ef3#Gh4\$'), findsOneWidget);

      await tester.tap(find.byTooltip('Copia password'));
      await tester.pumpAndSettle();

      expect(copiedText, 'Ab1!Cd2@Ef3#Gh4\$');
      expect(find.text('Password copiata negli appunti!'), findsOneWidget);
    },
  );

  testWidgets(
    'Sends passphrase payload with custom options and displays result',
    (WidgetTester tester) async {
      Map<String, dynamic>? capturedBody;

      final mockClient = MockClient((request) async {
        capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({'password': 'Treno_Nuvola_Lampada42_Fiume_Sole'}),
          200,
        );
      });

      await tester.pumpWidget(
        PasswordGeneratorApp(
          service: HttpPasswordGeneratorService(client: mockClient),
        ),
      );

      await tester.tap(find.text('Passphrase'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Numero di Parole'),
        '5',
      );
      await tester.enterText(find.widgetWithText(TextField, 'Separatore'), '_');

      await tester.tap(find.text('Iniziali Maiuscole'));
      await tester.tap(find.text('Includi Numeri'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Genera Password'));
      await tester.pumpAndSettle();

      expect(capturedBody, {
        'mode': 'passphrase',
        'wordCount': 5,
        'separator': '_',
        'capitalize': true,
        'number': true,
      });
      expect(find.text('Treno_Nuvola_Lampada42_Fiume_Sole'), findsOneWidget);
    },
  );

  testWidgets(
    'Displays backend 400 validation error and clears it on mode switch',
    (WidgetTester tester) async {
      final mockClient = MockClient((_) async {
        return http.Response(
          jsonEncode({'error': 'Word count must be between 2 and 20.'}),
          400,
        );
      });

      await tester.pumpWidget(
        PasswordGeneratorApp(
          service: HttpPasswordGeneratorService(client: mockClient),
        ),
      );

      await tester.tap(find.text('Passphrase'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Numero di Parole'),
        '1',
      );
      await tester.tap(find.text('Genera Password'));
      await tester.pumpAndSettle();

      expect(find.text('Word count must be between 2 and 20.'), findsOneWidget);

      await tester.tap(find.text('Password'));
      await tester.pumpAndSettle();

      expect(find.text('Word count must be between 2 and 20.'), findsNothing);
    },
  );

  testWidgets('Triggers generation when pressing Enter in an input field', (
    WidgetTester tester,
  ) async {
    var callCount = 0;

    final mockClient = MockClient((_) async {
      callCount++;
      return http.Response(jsonEncode({'password': 'KeyboardSubmit1!'}), 200);
    });

    await tester.pumpWidget(
      PasswordGeneratorApp(
        service: HttpPasswordGeneratorService(client: mockClient),
      ),
    );

    await tester.enterText(find.widgetWithText(TextField, 'Lunghezza'), '16');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(callCount, 1);
    expect(find.text('KeyboardSubmit1!'), findsOneWidget);
  });
}
