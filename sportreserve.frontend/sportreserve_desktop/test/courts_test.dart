import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';
import 'package:sportreserve_desktop/features/courts/presentation/court_list_view.dart';
import 'package:sportreserve_desktop/features/facilities/presentation/facility_list_page.dart';
import 'package:sportreserve_desktop/widgets/table_action.dart';

import 'support/auth_overrides.dart';
import 'support/facility_fixtures.dart';
import 'support/fake_backend.dart';

void main() {
  setUpAll(initializeAppFormatting);

  late FakeBackend backend;

  setUp(() {
    backend = FakeBackend();
    stubLookups(backend);
    backend.responses['GET /facilities'] = (_) =>
        jsonResponse(pageJson([facilityJson(1, 'SC Neretva')]), 200);
    backend.responses['GET /courts'] = (_) =>
        jsonResponse(pageJson([courtJson(5, 'Teren A')]), 200);
  });

  /// Naziv, kapacitet i cijena; objekat je u panelu zadan, pa je njegovo polje samo prikaz.
  Future<void> fillCourtForm(WidgetTester tester, {int offset = 0}) async {
    final fields = dialogFields();
    await tester.enterText(fields.at(offset), 'Teren C');
    await tester.enterText(fields.at(offset + 1), '4');
    await tester.enterText(fields.at(offset + 2), '45,50');
  }

  testWidgets('teren dodan iz panela pripada odabranom objektu, a objekat '
      'dobije novi broj terena', (tester) async {
    backend.responses['POST /courts'] = (_) =>
        jsonResponse(courtJson(7, 'Teren C', price: 45.5), 201);
    await pumpDesktopPage(tester, backend, const FacilityListPage());
    await tester.tap(find.text('SC Neretva'));
    await tester.pumpAndSettle();
    final facilityLoads = backend.sent('GET', '/facilities').length;
    backend.responses['GET /facilities'] = (_) => jsonResponse(
      pageJson([facilityJson(1, 'SC Neretva', courtCount: 3)]),
      200,
    );

    await tester.tap(find.text('Dodaj teren'));
    await tester.pumpAndSettle();
    await fillCourtForm(tester, offset: 1);
    await selectInDialog(tester, 0, 'Mali fudbal');
    await selectInDialog(tester, 1, 'Umjetna trava');
    await selectInDialog(tester, 2, 'Otvoreni');
    await tester.tap(find.text('Sačuvaj'));
    await tester.pumpAndSettle();

    expect(jsonDecode(backend.sent('POST', '/courts').single.body), {
      'name': 'Teren C',
      'sportId': 21,
      'surfaceTypeId': 31,
      'courtTypeId': 41,
      'capacity': 4,
      'slotDurationMinutes': 60,
      'price': 45.5,
      'isActive': true,
      'sportsFacilityId': 1,
    });
    expect(find.text('Teren Teren C je dodan.'), findsOneWidget);
    expect(find.text('45,50 KM'), findsOneWidget);
    expect(
      backend.sent('GET', '/facilities').length,
      greaterThan(facilityLoads),
    );
    expect(find.text('3'), findsOneWidget, reason: 'novi broj terena');
  });

  testWidgets(
    'izmjena ne šalje objekat i nudi podlogu koja više nije aktivna',
    (tester) async {
      backend.responses['GET /courts'] = (_) => jsonResponse(
        pageJson([
          courtJson(5, 'Teren A', surfaceTypeId: 39, surfaceTypeName: 'Šljaka'),
        ]),
        200,
      );
      backend.responses['PUT /courts/5'] = (_) => jsonResponse(
        courtJson(5, 'Teren A', surfaceTypeId: 39, surfaceTypeName: 'Šljaka'),
        200,
      );
      await pumpDesktopPage(tester, backend, const CourtListView());

      await tester.tap(find.text('Uredi'));
      await tester.pumpAndSettle();
      expect(find.text('Uredi: Teren A'), findsOneWidget);
      expect(
        find.text('Teren se ne premješta u drugi objekat.'),
        findsOneWidget,
      );
      expect(
        find.descendant(of: find.byType(Dialog), matching: find.text('Šljaka')),
        findsOneWidget,
      );
      await tester.enterText(dialogFields().at(3), '50.00');
      await tester.tap(find.text('Sačuvaj'));
      await tester.pumpAndSettle();

      final body = jsonDecode(backend.sent('PUT', '/courts/5').single.body);
      expect(body.containsKey('sportsFacilityId'), isFalse);
      expect(body['surfaceTypeId'], 39);
      expect(body['price'], 50);
      expect(find.text('Teren Teren A je izmijenjen.'), findsOneWidget);
    },
  );

  testWidgets('cijena s tri decimale se ne šalje', (tester) async {
    await pumpDesktopPage(tester, backend, const CourtListView());

    await tester.tap(find.text('Novi teren'));
    await tester.pumpAndSettle();
    await selectInDialog(tester, 0, 'SC Neretva');
    await fillCourtForm(tester);
    await tester.enterText(dialogFields().at(2), '45,505');
    await tester.tap(find.text('Sačuvaj'));
    await tester.pumpAndSettle();

    expect(
      find.text('Cijena termina može imati najviše 2 decimale.'),
      findsOneWidget,
    );
    expect(find.text('Sport je obavezan.'), findsOneWidget);
    expect(backend.sent('POST', '/courts'), isEmpty);
  });

  testWidgets('trajanje termina nudi samo 30, 60 i 90 minuta', (tester) async {
    await pumpDesktopPage(tester, backend, const CourtListView());

    await tester.tap(find.text('Novi teren'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('60 min').last);
    await tester.pumpAndSettle();

    for (final minutes in [30, 60, 90]) {
      expect(find.text('$minutes min'), findsWidgets);
    }
    expect(find.text('45 min'), findsNothing);
  });

  testWidgets('ekran Tereni filtrira po objektu i sportu', (tester) async {
    await pumpDesktopPage(tester, backend, const CourtListView());

    expect(find.text('SC Neretva'), findsOneWidget, reason: 'kolona Objekat');
    await tester.tap(find.text('Svi objekti'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SC Neretva').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Svi sportovi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mali fudbal').last);
    await tester.pumpAndSettle();

    final query = backend.sent('GET', '/courts').last.url.queryParameters;
    expect(query['sportsFacilityId'], '1');
    expect(query['sportId'], '21');
  });

  testWidgets('bez aktivnih objekata forma terena se ne otvara', (
    tester,
  ) async {
    await pumpDesktopPage(tester, backend, const CourtListView());
    backend.responses['GET /facilities'] = (_) =>
        jsonResponse(pageJson(const []), 200);

    await tester.tap(find.text('Novi teren'));
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsNothing);
    expect(
      find.text(
        'Nema aktivnih objekata. Teren pripada objektu: prvo dodajte ili '
        'aktivirajte objekat na ekranu Sportski objekti.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('bez aktivnih sportova nudi se dodavanje sporta', (tester) async {
    backend.responses['GET /sports'] = (request) =>
        request.url.queryParameters['isActive'] == 'true'
        ? jsonResponse(pageJson(const []), 200)
        : jsonResponse(pageJson([referenceJson(21, 'Mali fudbal')]), 200);
    await pumpDesktopPage(tester, backend, const CourtListView());

    await tester.tap(find.text('Novi teren'));
    await tester.pumpAndSettle();

    expect(find.text('Nema aktivnih sportova'), findsOneWidget);
    await tester.tap(find.text('Odustani'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('poruka "u upotrebi" pri brisanju terena ide u SnackBar', (
    tester,
  ) async {
    const inUse =
        'Teren Teren A se ne može obrisati jer ga koriste: rezervacije (12). '
        'Umjesto brisanja ga deaktivirajte.';
    backend.responses['DELETE /courts/5'] = (_) =>
        jsonResponse({'message': inUse}, 400);
    await pumpDesktopPage(tester, backend, const CourtListView());

    await tester.tap(find.text('Obriši'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Obriši'));
    await tester.pumpAndSettle();

    expect(find.text(inUse), findsOneWidget);
    expect(find.text('Teren A'), findsOneWidget);
  });

  testWidgets('teren u upotrebi se ne može obrisati, uz razlog', (
    tester,
  ) async {
    backend.responses['GET /courts'] = (_) => jsonResponse(
      pageJson([courtJson(5, 'Teren A'), courtJson(6, 'Teren B')]),
      200,
    );
    backend.responses['GET /courts/used-ids'] = (_) => jsonResponse([5], 200);
    await pumpDesktopPage(tester, backend, const CourtListView());

    final query = backend.sent('GET', '/courts/used-ids').single.url;
    expect(query.queryParametersAll['ids'], ['5', '6']);
    expect(find.byTooltip(TableAction.inUseReason), findsOneWidget);
    final buttons = tester.widgetList<TextButton>(
      find.widgetWithText(TextButton, 'Obriši'),
    );
    expect(buttons.map((button) => button.onPressed == null), [true, false]);
  });

  testWidgets('lista terena radi i kad podatak o upotrebi nije dostupan', (
    tester,
  ) async {
    backend.responses['GET /courts/used-ids'] = (_) =>
        jsonResponse({'message': 'Greška.'}, 500);
    await pumpDesktopPage(tester, backend, const CourtListView());

    expect(find.text('Teren A'), findsOneWidget);
    expect(find.text('Greška.'), findsNothing);
  });

  testWidgets('deaktivacija jedinog zapisa zadnje stranice uz filter vraća na '
      'prethodnu', (tester) async {
    backend.responses['GET /courts'] = (_) => jsonResponse({
      ...pageJson([courtJson(5, 'Teren A')]),
      'totalCount': 21,
    }, 200);
    backend.responses['PUT /courts/5'] = (_) =>
        jsonResponse({...courtJson(5, 'Teren A'), 'isActive': false}, 200);
    await pumpDesktopPage(tester, backend, const CourtListView());
    await expectPreviousPageAfterDeactivation(tester, backend, '/courts');
  });
}
