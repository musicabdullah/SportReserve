import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';
import 'package:sportreserve_mobile/app.dart';

import 'support/auth_overrides.dart';
import 'support/facility_fixtures.dart';

Future<void> _pumpApp(
  WidgetTester tester, {
  required SessionStorage storage,
  required MockClientHandler handler,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: authOverrides(storage: storage, handler: handler),
      child: const MobileApp(),
    ),
  );
  await tester.pumpAndSettle();
}

/// Polje forme po labeli iznad njega (labela je velikim slovima).
Finder _field(String label) => find.descendant(
  of: find.ancestor(of: find.text(label), matching: find.byType(Column)).first,
  matching: find.byType(TextFormField),
);

Future<void> _enter(WidgetTester tester, String label, String text) async {
  await tester.ensureVisible(_field(label));
  await tester.enterText(_field(label), text);
}

Future<void> _tapButton(WidgetTester tester, String label) async {
  final button = find.widgetWithText(FilledButton, label);
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

Future<void> _fillRegistration(WidgetTester tester) async {
  await _enter(tester, 'IME', 'Amra');
  await _enter(tester, 'PREZIME', 'Hodžić');
  await _enter(tester, 'KORISNIČKO IME', 'amra.h');
  await _enter(tester, 'EMAIL', 'mobile@example.com');
  await _enter(tester, 'TELEFON', '061 123 456');
  await _enter(tester, 'LOZINKA', 'lozinka1');
  await _enter(tester, 'POTVRDA LOZINKE', 'lozinka1');
}

Map<String, Object?> _authResponse() => {
  'token': 'novi',
  'expiresUtc': DateTime.now()
      .toUtc()
      .add(const Duration(hours: 1))
      .toIso8601String(),
  'user': userJson,
};

void main() {
  setUpAll(initializeAppFormatting);

  testWidgets('bez sesije otvara se prijava s linkovima', (tester) async {
    await _pumpApp(
      tester,
      storage: MemorySessionStorage(),
      handler: (_) async => fail('Bez sesije nema poziva API-ja'),
    );

    expect(find.widgetWithText(FilledButton, 'Prijava'), findsOneWidget);
    expect(find.text('Zaboravljena lozinka?'), findsOneWidget);
    expect(find.text('Nemate račun? Registrujte se'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('zauzet email se vidi ispod polja Email', (tester) async {
    await _pumpApp(
      tester,
      storage: MemorySessionStorage(),
      handler: (_) async => jsonResponse({
        'message': 'Podaci nisu ispravni.',
        'errors': {
          'email': ['Email je već registrovan.'],
        },
      }, 400),
    );
    await tester.tap(find.text('Nemate račun? Registrujte se'));
    await tester.pumpAndSettle();

    await _fillRegistration(tester);
    await _tapButton(tester, 'Registruj se');

    final emailField = find.ancestor(
      of: find.text('Email je već registrovan.'),
      matching: find.byType(TextFormField),
    );
    expect(emailField, findsOneWidget);
    expect(find.text('Registracija'), findsOneWidget);
  });

  testWidgets('registracija odmah prijavljuje korisnika', (tester) async {
    final storage = MemorySessionStorage();
    late Map<String, dynamic> body;
    await _pumpApp(
      tester,
      storage: storage,
      handler: (request) async {
        final home = homeResponse(request);
        if (home != null) return home;
        body = jsonDecode(request.body) as Map<String, dynamic>;
        return jsonResponse(_authResponse(), 201);
      },
    );
    await tester.tap(find.text('Nemate račun? Registrujte se'));
    await tester.pumpAndSettle();

    await _fillRegistration(tester);
    await _tapButton(tester, 'Registruj se');

    expect(body['username'], 'amra.h');
    expect(body['confirmPassword'], 'lozinka1');
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Dobro došli, Amra! Račun je kreiran.'), findsOneWidget);
    expect(storage.token?.token, 'novi');
  });

  testWidgets('reset lozinke: kod, nova lozinka i povratak na prijavu', (
    tester,
  ) async {
    final paths = <String>[];
    await _pumpApp(
      tester,
      storage: MemorySessionStorage(),
      handler: (request) async {
        paths.add(request.url.path);
        return request.url.path == '/auth/forgot-password'
            ? jsonResponse({'message': 'Poslali smo kod na email.'}, 200)
            : jsonResponse({
                'message':
                    'Lozinka je promijenjena. Prijavite se novom lozinkom.',
              }, 200);
      },
    );
    await tester.tap(find.text('Zaboravljena lozinka?'));
    await tester.pumpAndSettle();

    await _enter(tester, 'EMAIL', 'mobile@example.com');
    await _tapButton(tester, 'Pošalji kod');

    expect(find.text('Poslali smo kod na email.'), findsOneWidget);
    expect(find.text('Novi kod možete zatražiti za 60 s.'), findsOneWidget);
    final resend = find.widgetWithText(TextButton, 'Pošalji novi kod');
    expect(tester.widget<TextButton>(resend).onPressed, isNull);

    await _enter(tester, 'KOD IZ EMAILA', '123456');
    await _enter(tester, 'NOVA LOZINKA', 'novalozinka1');
    await _enter(tester, 'POTVRDA LOZINKE', 'novalozinka1');
    await _tapButton(tester, 'Promijeni lozinku');

    expect(paths, ['/auth/forgot-password', '/auth/reset-password']);
    expect(
      find.text('Lozinka je promijenjena. Prijavite se novom lozinkom.'),
      findsOneWidget,
    );
    expect(find.widgetWithText(FilledButton, 'Prijava'), findsOneWidget);
  });

  testWidgets('pogrešan kod prikazuje poruku backenda ispod forme', (
    tester,
  ) async {
    await _pumpApp(
      tester,
      storage: MemorySessionStorage(),
      handler: (request) async => request.url.path == '/auth/forgot-password'
          ? jsonResponse({'message': 'Poslali smo kod na email.'}, 200)
          : jsonResponse({'message': 'Kod nije ispravan ili je istekao.'}, 400),
    );
    await tester.tap(find.text('Zaboravljena lozinka?'));
    await tester.pumpAndSettle();
    await _enter(tester, 'EMAIL', 'mobile@example.com');
    await _tapButton(tester, 'Pošalji kod');

    await _enter(tester, 'KOD IZ EMAILA', '000000');
    await _enter(tester, 'NOVA LOZINKA', 'novalozinka1');
    await _enter(tester, 'POTVRDA LOZINKE', 'novalozinka1');
    await _tapButton(tester, 'Promijeni lozinku');

    expect(find.text('Kod nije ispravan ili je istekao.'), findsOneWidget);
    expect(find.text('Zaboravljena lozinka'), findsOneWidget);

    // Odbrojavanje se završava, pa dugme za novi kod postaje dostupno.
    await tester.pump(const Duration(seconds: 61));
    final resend = find.widgetWithText(TextButton, 'Pošalji novi kod');
    expect(tester.widget<TextButton>(resend).onPressed, isNotNull);
  });

  testWidgets('"Promijeni email" vraća na prvi korak uz odbrojavanje', (
    tester,
  ) async {
    await _pumpApp(
      tester,
      storage: MemorySessionStorage(),
      handler: (_) async =>
          jsonResponse({'message': 'Poslali smo kod na email.'}, 200),
    );
    await tester.tap(find.text('Zaboravljena lozinka?'));
    await tester.pumpAndSettle();
    await _enter(tester, 'EMAIL', 'pogresan@example.com');
    await _tapButton(tester, 'Pošalji kod');

    final change = find.widgetWithText(TextButton, 'Promijeni email');
    await tester.ensureVisible(change);
    await tester.tap(change);
    await tester.pumpAndSettle();

    expect(find.text('KOD IZ EMAILA'), findsNothing);
    expect(tester.widget<TextFormField>(_field('EMAIL')).enabled, isTrue);
    final send = find.widgetWithText(FilledButton, 'Pošalji kod');
    expect(tester.widget<FilledButton>(send).onPressed, isNull);
    expect(find.textContaining('Novi kod možete zatražiti za'), findsOneWidget);

    await tester.pump(const Duration(seconds: 61));
    expect(tester.widget<FilledButton>(send).onPressed, isNotNull);
  });

  testWidgets('odjava s profila vraća na prijavu', (tester) async {
    final storage = MemorySessionStorage(validToken());
    final paths = <String>[];
    await _pumpApp(
      tester,
      storage: storage,
      handler: (request) async {
        final home = homeResponse(request);
        if (home != null) return home;
        paths.add(request.url.path);
        return request.url.path == '/users/me'
            ? jsonResponse(userJson, 200)
            : http.Response('', 204);
      },
    );

    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    expect(find.text('Amra Hodžić'), findsOneWidget);

    // Profil je duži od ekrana, a pri otvaranju se čita ponovo.
    await tester.scrollUntilVisible(find.text('Odjava'), 200);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Odjava'));
    await tester.pumpAndSettle();

    expect(paths, ['/users/me', '/users/me', '/auth/logout']);
    expect(storage.token, isNull);
    expect(find.widgetWithText(FilledButton, 'Prijava'), findsOneWidget);
  });
}
