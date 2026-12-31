import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';
import 'package:sportreserve_mobile/features/profile/data/profile_api.dart';

import 'support/auth_overrides.dart';
import 'support/profile_fixtures.dart';

Finder _field(String label) => find.descendant(
  of: find.widgetWithText(SrTextField, label.toUpperCase()),
  matching: find.byType(TextFormField),
);

Map<String, Object?> _error(String field, String message) => {
  'message': 'Poslani podaci nisu ispravni.',
  'errors': {
    field: [message],
  },
};

void main() {
  setUpAll(initializeAppFormatting);

  testWidgets('profil prikazuje podatke, a bez slike inicijale', (
    tester,
  ) async {
    useLargeScreen(tester);
    final backend = profileBackend();
    await openProfile(tester, backend);

    for (final text in [
      'Amra Hodžić',
      'AH',
      'mobile@example.com',
      '061 123 456',
      'Mostar',
      '01.06.2026.',
      '24',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(backend.sent('GET', '/users/me/image'), isEmpty);
  });

  testWidgets('sačuvana slika se učita s backenda', (tester) async {
    useLargeScreen(tester);
    final backend = profileBackend();
    backend.responses['GET /users/me'] = (_) =>
        jsonResponse({...userJson, 'hasImage': true}, 200);
    backend.responses['GET /users/me/image'] = (_) =>
        http.Response.bytes(pngBytes, 200);
    await openProfile(tester, backend);

    expect(find.byType(Image), findsOneWidget);
    expect(find.text('AH'), findsNothing);
  });

  testWidgets('slika dodana na drugom uređaju vidi se na prvo osvježavanje', (
    tester,
  ) async {
    useLargeScreen(tester);
    final backend = profileBackend();
    await openProfile(tester, backend);
    expect(find.text('AH'), findsOneWidget);

    backend.responses['GET /users/me'] = (_) =>
        jsonResponse({...userJson, 'hasImage': true}, 200);
    backend.responses['GET /users/me/image'] = (_) =>
        http.Response.bytes(pngBytes, 200);
    await tester.drag(find.byType(ListView), const Offset(0, 400));
    await tester.pumpAndSettle();

    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('bez veze osvježavanje profila prikaže jednu poruku', (
    tester,
  ) async {
    useLargeScreen(tester);
    final backend = profileBackend();
    backend.responses['GET /users/me'] = (_) =>
        jsonResponse({...userJson, 'hasImage': true}, 200);
    backend.responses['GET /users/me/image'] = (_) =>
        http.Response.bytes(pngBytes, 200);
    await openProfile(tester, backend);
    final imageLoads = backend.sent('GET', '/users/me/image').length;

    backend.responses['GET /users/me'] = (_) =>
        throw http.ClientException('offline');
    backend.responses['GET /users/me/image'] = (_) =>
        throw http.ClientException('offline');
    await tester.drag(find.byType(ListView), const Offset(0, 400));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(ApiClient.unavailableMessage), findsOneWidget);
    expect(backend.sent('GET', '/users/me/image'), hasLength(imageLoads));
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('izmjena samo telefona šalje i ostale, nepromijenjene podatke', (
    tester,
  ) async {
    useLargeScreen(tester);
    final backend = profileBackend();
    // Korisnikov grad (id 1) nije među aktivnim gradovima.
    backend.responses['PUT /users/me'] = (_) =>
        jsonResponse({...userJson, 'phone': '062 111 222'}, 200);
    await openProfile(tester, backend);
    await tester.tap(find.text('Izmijeni podatke'));
    await tester.pumpAndSettle();
    expect(find.text('Mostar'), findsOneWidget);

    await tester.enterText(_field('Telefon'), '062 111 222');
    await tester.tap(find.widgetWithText(FilledButton, 'Sačuvaj'));
    await tester.pumpAndSettle();

    expect(jsonDecode(backend.sent('PUT', '/users/me').single.body), {
      'firstName': 'Amra',
      'lastName': 'Hodžić',
      'phone': '062 111 222',
      'cityId': 1,
    });
    expect(find.text('Podaci profila su sačuvani.'), findsOneWidget);
    expect(find.text('062 111 222'), findsOneWidget);
  });

  testWidgets('neispravan telefon se ne šalje', (tester) async {
    useLargeScreen(tester);
    final backend = profileBackend();
    await openProfile(tester, backend);
    await tester.tap(find.text('Izmijeni podatke'));
    await tester.pumpAndSettle();

    await tester.enterText(_field('Telefon'), '061-abc');
    await tester.tap(find.widgetWithText(FilledButton, 'Sačuvaj'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Telefon mora imati'), findsOneWidget);
    expect(backend.sent('PUT', '/users/me'), isEmpty);
  });

  testWidgets('pogrešna trenutna lozinka je ispod polja, pa ispravna prolazi', (
    tester,
  ) async {
    useLargeScreen(tester);
    final backend = profileBackend();
    backend.responses['PUT /users/me/password'] = (_) => jsonResponse(
      _error('currentPassword', 'Trenutna lozinka nije ispravna.'),
      400,
    );
    await openProfile(tester, backend);
    await tester.tap(find.text('Promijeni lozinku'));
    await tester.pumpAndSettle();
    final submit = find.widgetWithText(FilledButton, 'Promijeni lozinku');

    await tester.enterText(_field('Trenutna lozinka'), 'test');
    await tester.enterText(_field('Nova lozinka'), 'NovaLozinka1');
    await tester.enterText(_field('Potvrda lozinke'), 'NovaLozinka1');
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.widgetWithText(SrTextField, 'TRENUTNA LOZINKA'),
        matching: find.text('Trenutna lozinka nije ispravna.'),
      ),
      findsOneWidget,
    );

    backend.responses['PUT /users/me/password'] = (_) => http.Response('', 204);
    await tester.enterText(_field('Trenutna lozinka'), 'test1');
    // Greška servera nestaje u sljedećem kadru, pa je dugme tek tada ponovo korisno.
    await tester.pump();
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Lozinka je promijenjena.'), findsOneWidget);
    expect(find.text('Amra Hodžić'), findsOneWidget);
  });

  testWidgets('izabrana slika se pošalje i odmah prikaže', (tester) async {
    useLargeScreen(tester);
    final backend = profileBackend();
    backend.responses['PUT /users/me/image'] = (_) => http.Response('', 204);
    await openProfile(tester, backend, picked: pngBytes);

    await tester.tap(find.text('Promijeni sliku'));
    await tester.pumpAndSettle();

    final request = backend.sent('PUT', '/users/me/image').single;
    expect(request.headers['content-type'], startsWith('multipart/form-data'));
    expect(find.text('Slika profila je promijenjena.'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('kasno pročitana stara slika ne prepisuje novu', (tester) async {
    useLargeScreen(tester);
    final backend = profileBackend();
    final oldImage = Completer<http.Response>();
    backend.responses['GET /users/me'] = (_) =>
        jsonResponse({...userJson, 'hasImage': true}, 200);
    backend.responses['GET /users/me/image'] = (_) => oldImage.future;
    backend.responses['PUT /users/me/image'] = (_) => http.Response('', 204);
    await openProfile(tester, backend, picked: pngBytes);
    await tester.tap(find.text('Promijeni sliku'));
    await tester.pumpAndSettle();

    oldImage.complete(http.Response.bytes([1, 2, 3], 200));
    await tester.pumpAndSettle();

    final image = tester.widget<Image>(find.byType(Image)).image;
    expect((image as MemoryImage).bytes, pngBytes);
  });

  testWidgets('prevelika slika se ne šalje', (tester) async {
    useLargeScreen(tester);
    final backend = profileBackend();
    await openProfile(
      tester,
      backend,
      picked: Uint8List(ProfileApi.maxImageBytes + 1),
    );
    await tester.tap(find.text('Promijeni sliku'));
    await tester.pumpAndSettle();
    expect(find.text('Slika može imati najviše 2 MB.'), findsOneWidget);
    expect(backend.sent('PUT', '/users/me/image'), isEmpty);
  });

  testWidgets('odustajanje od izbora ostavlja profil bez greške', (
    tester,
  ) async {
    useLargeScreen(tester);
    final backend = profileBackend();
    await openProfile(tester, backend);
    await tester.tap(find.text('Promijeni sliku'));
    await tester.pumpAndSettle();

    expect(backend.sent('PUT', '/users/me/image'), isEmpty);
    expect(find.text('Promijeni sliku').hitTestable(), findsOneWidget);
  });

  testWidgets('sliku koju backend odbije prati njegova poruka', (tester) async {
    useLargeScreen(tester);
    final backend = profileBackend();
    backend.responses['PUT /users/me/image'] = (_) => jsonResponse(
      _error('image', 'Slika mora biti u formatu JPEG ili PNG.'),
      400,
    );
    await openProfile(tester, backend, picked: pngBytes);
    await tester.tap(find.text('Promijeni sliku'));
    await tester.pumpAndSettle();

    expect(
      find.text('Slika mora biti u formatu JPEG ili PNG.'),
      findsOneWidget,
    );
    expect(find.text('AH'), findsOneWidget);
  });
}
