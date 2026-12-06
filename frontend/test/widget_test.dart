import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/main.dart';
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

  testWidgets('Sends password payload and displays generated password', (
    WidgetTester tester,
  ) async {
    Map<String, dynamic>? capturedBody;

    final mockClient = MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.toString(), 'http://localhost:5000/genera-password');
      capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(jsonEncode({'password': 'Ab1!Cd2@Ef3#Gh4\$'}), 200);
    });

    await tester.pumpWidget(PasswordGeneratorApp(httpClient: mockClient));

    await tester.tap(find.text('Genera Password'));
    await tester.pumpAndSettle();

    expect(capturedBody, {
      'mode': 'password',
      'length': 16,
      'number': true,
      'symbol': true,
    });
    expect(find.text('Ab1!Cd2@Ef3#Gh4\$'), findsOneWidget);
  });

  testWidgets('Sends passphrase payload with custom options and displays result', (
    WidgetTester tester,
  ) async {
    Map<String, dynamic>? capturedBody;

    final mockClient = MockClient((request) async {
      capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode({'password': 'Treno_Nuvola_Lampada42_Fiume_Sole'}),
        200,
      );
    });

    await tester.pumpWidget(PasswordGeneratorApp(httpClient: mockClient));

    // Switch to passphrase mode
    await tester.tap(find.text('Passphrase'));
    await tester.pumpAndSettle();

    // Configure word count and separator
    await tester.enterText(
      find.widgetWithText(TextField, 'Numero di Parole'),
      '5',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Separatore'),
      '_',
    );

    // Enable capitalize and numbers
    await tester.tap(find.text('Iniziali Maiuscole'));
    await tester.tap(find.text('Includi Numeri'));
    await tester.pumpAndSettle();

    // Generate passphrase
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
  });

  testWidgets('Displays backend 400 validation error message', (
    WidgetTester tester,
  ) async {
    final mockClient = MockClient((request) async {
      return http.Response(
        jsonEncode({'error': 'Word count must be between 2 and 20.'}),
        400,
      );
    });

    await tester.pumpWidget(PasswordGeneratorApp(httpClient: mockClient));

    await tester.tap(find.text('Passphrase'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Numero di Parole'),
      '1',
    );
    await tester.tap(find.text('Genera Password'));
    await tester.pumpAndSettle();

    expect(find.text('Word count must be between 2 and 20.'), findsOneWidget);
  });
}
