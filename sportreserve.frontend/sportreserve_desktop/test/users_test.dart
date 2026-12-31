import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sportreserve_core/sportreserve_core.dart';
import 'package:sportreserve_desktop/features/users/presentation/user_list_page.dart';

import 'support/auth_overrides.dart';
import 'support/facility_fixtures.dart';
import 'support/fake_backend.dart';
import 'support/reservation_fixtures.dart';
import 'support/user_fixtures.dart';

// PNG od jednog piksela.
const String _png =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

void main() {
  setUpAll(initializeAppFormatting);

  late FakeBackend backend;

  setUp(() {
    backend = FakeBackend();
    stubLookups(backend);
    backend.responses['GET /users'] = (_) => jsonResponse(
      pageJson([
        userJson(3, hasImage: true),
        userJson(
          4,
          firstName: 'Dino',
          lastName: 'Karić',
          email: 'dino@example.com',
          cityName: null,
          active: false,
        ),
      ]),
      200,
    );
    backend.responses['GET /users/3/image'] = (_) =>
        http.Response.bytes(base64Decode(_png), 200);
    backend.responses['GET /users/3'] = (_) =>
        jsonResponse(userDetailsJson(3), 200);
    backend.responses['GET /admin/reservations'] = (_) => jsonResponse(
      pageJson([reservationJson(7, start: DateTime.utc(2026, 12, 28, 18))]),
      200,
    );
  });

  testWidgets('slika se traži samo za korisnika koji je ima, ostali imaju '
      'inicijale', (tester) async {
    await pumpDesktopPage(tester, backend, const UserListPage());

    expect(backend.sent('GET', '/users/3/image'), hasLength(1));
    expect(backend.sent('GET', '/users/4/image'), isEmpty);
    expect(find.bySemanticsLabel('Slika profila'), findsOneWidget);
    expect(find.text('DK'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
    expect(find.text('Neaktivan'), findsOneWidget);
  });

  testWidgets('slika koja se ne učita ostavlja inicijale bez poruke', (
    tester,
  ) async {
    backend.responses['GET /users/3/image'] = (_) =>
        jsonResponse({'message': 'Korisnik nema sliku profila.'}, 404);
    await pumpDesktopPage(tester, backend, const UserListPage());

    expect(find.text('AH'), findsOneWidget);
    expect(find.text('Korisnik nema sliku profila.'), findsNothing);
  });

  testWidgets('pretraga i filter grada idu u upit', (tester) async {
    await pumpDesktopPage(tester, backend, const UserListPage());

    await tester.enterText(find.byType(SrTextField), 'amra');
    await tester.tap(find.text('Svi gradovi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mostar').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Svi statusi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aktivni').last);
    await tester.pumpAndSettle();

    final query = backend.sent('GET', '/users').last.url.queryParameters;
    expect(query['fts'], 'amra');
    expect(query['cityId'], '11');
    expect(query['isActive'], 'true');
  });

  testWidgets('klik na red prikazuje podatke, brojeve po statusu i historiju', (
    tester,
  ) async {
    await pumpDesktopPage(tester, backend, const UserListPage());

    await tester.tap(find.text('Amra Hodžić'));
    await tester.pumpAndSettle();

    expect(find.text('amra.hodzic'), findsOneWidget);
    // U redu tabele i u detaljima, a s backenda se čita jednom.
    expect(find.bySemanticsLabel('Slika profila'), findsNWidgets(2));
    expect(backend.sent('GET', '/users/3/image'), hasLength(1));
    expect(find.text('Završena: 7'), findsOneWidget);
    expect(find.text('Otkazana: 1'), findsOneWidget);
    expect(find.text('R-2026-01482'), findsOneWidget);
    final history = backend.sent('GET', '/admin/reservations').single;
    expect(history.url.queryParameters['userId'], '3');
  });

  testWidgets('deaktivacija kaže koliko će rezervacija otkazati i osvježi '
      'detalj', (tester) async {
    backend.responses['POST /users/3/deactivate'] = (_) =>
        jsonResponse(userDetailsJson(3, active: false, upcoming: 0), 200);
    await pumpDesktopPage(tester, backend, const UserListPage());
    await tester.tap(find.text('Amra Hodžić'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Deaktiviraj'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('rezervacija koje će biti otkazane: 2.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Deaktiviraj').last);
    await tester.pumpAndSettle();

    expect(backend.sent('POST', '/users/3/deactivate'), hasLength(1));
    expect(find.text('Korisnik Amra Hodžić je deaktiviran.'), findsOneWidget);
    // Detalj: izbor reda, broj za dijalog i osvježavanje poslije akcije.
    expect(backend.sent('GET', '/users/3'), hasLength(3));
    expect(backend.sent('GET', '/users'), hasLength(2));
  });

  testWidgets('deaktivacija jedinog korisnika zadnje stranice uz filter vraća '
      'na prethodnu', (tester) async {
    backend.responses['GET /users'] = (_) => jsonResponse({
      ...pageJson([userJson(3)]),
      'totalCount': 21,
    }, 200);
    backend.responses['POST /users/3/deactivate'] = (_) =>
        jsonResponse(userDetailsJson(3, active: false, upcoming: 0), 200);
    await pumpDesktopPage(tester, backend, const UserListPage());
    await tester.tap(find.text('Svi statusi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aktivni').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Sljedeća stranica'));
    await tester.pumpAndSettle();
    expect(backend.sent('GET', '/users').last.url.queryParameters['page'], '2');

    await tester.tap(find.text('Deaktiviraj'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Deaktiviraj').last);
    await tester.pumpAndSettle();

    expect(backend.sent('GET', '/users').last.url.queryParameters['page'], '1');
  });

  testWidgets('odustajanje od deaktivacije ne šalje zahtjev', (tester) async {
    backend.responses['GET /users/3'] = (_) =>
        jsonResponse(userDetailsJson(3, upcoming: 0), 200);
    await pumpDesktopPage(tester, backend, const UserListPage());

    await tester.tap(find.text('Deaktiviraj'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Nema predstojećih rezervacija.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Odustani'));
    await tester.pumpAndSettle();

    expect(backend.sent('POST', '/users/3/deactivate'), isEmpty);
  });

  testWidgets('aktivacija traži potvrdu, a greška backenda se prikaže', (
    tester,
  ) async {
    backend.responses['POST /users/4/activate'] = (_) =>
        jsonResponse({'message': 'Račun je već aktivan.'}, 400);
    await pumpDesktopPage(tester, backend, const UserListPage());

    await tester.tap(find.text('Aktiviraj'));
    await tester.pumpAndSettle();
    expect(backend.sent('POST', '/users/4/activate'), isEmpty);
    await tester.tap(find.text('Aktiviraj').last);
    await tester.pumpAndSettle();

    expect(backend.sent('POST', '/users/4/activate'), hasLength(1));
    expect(find.text('Račun je već aktivan.'), findsOneWidget);
  });
}
