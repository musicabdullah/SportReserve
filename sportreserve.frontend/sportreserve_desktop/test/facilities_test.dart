import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';
import 'package:sportreserve_desktop/features/facilities/presentation/facility_list_page.dart';

import 'support/auth_overrides.dart';
import 'support/facility_fixtures.dart';
import 'support/fake_backend.dart';

void main() {
  setUpAll(initializeAppFormatting);

  late FakeBackend backend;

  setUp(() {
    backend = FakeBackend();
    backend.responses['GET /facilities'] = (_) => jsonResponse(
      pageJson([
        facilityJson(1, 'SC Neretva'),
        facilityJson(
          2,
          'Fudbal park Zenica',
          cityId: 12,
          cityName: 'Zenica',
          sports: const [],
          courtCount: 0,
          active: false,
        ),
      ]),
      200,
    );
    backend.responses['GET /courts'] = (_) => jsonResponse(
      pageJson([courtJson(5, 'Teren A'), courtJson(6, 'Teren B')]),
      200,
    );
    stubLookups(backend);
  });

  Future<void> fillFacilityForm(WidgetTester tester) async {
    final fields = dialogFields();
    await tester.enterText(fields.at(0), 'Arena Centar');
    await tester.enterText(fields.at(1), 'Zmaja od Bosne 44');
    await tester.enterText(fields.at(2), '033 123 456');
    await tester.enterText(fields.at(3), 'Pon–Ned 08–22');
  }

  testWidgets('tabela prikazuje sportove i broj terena, bez ID-eva', (
    tester,
  ) async {
    await pumpDesktopPage(tester, backend, const FacilityListPage());

    expect(find.text('Mali fudbal, Košarka'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
    expect(find.text('Neaktivan'), findsOneWidget);
    expect(find.text('Prikazano 1–2 od 2'), findsOneWidget);
    expect(
      find.text('Odaberite objekat u tabeli da vidite njegove terene.'),
      findsOneWidget,
    );
    expect(backend.sent('GET', '/courts'), isEmpty);
  });

  testWidgets('filter grada i sporta ide u upit liste', (tester) async {
    await pumpDesktopPage(tester, backend, const FacilityListPage());

    await tester.tap(find.text('Svi gradovi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mostar').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Svi sportovi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mali fudbal').last);
    await tester.pumpAndSettle();

    final query = backend.sent('GET', '/facilities').last.url.queryParameters;
    expect(query['cityId'], '11');
    expect(query['sportId'], '21');
    expect(query['page'], '1');
  });

  testWidgets('klik na objekat prikazuje njegove terene', (tester) async {
    await pumpDesktopPage(tester, backend, const FacilityListPage());

    await tester.tap(find.text('SC Neretva'));
    await tester.pumpAndSettle();

    expect(find.text('Tereni objekta: SC Neretva'), findsOneWidget);
    expect(find.text('Teren A'), findsOneWidget);
    expect(find.text('60,00 KM'), findsNWidgets(2));
    expect(find.text('10 igrača'), findsNWidgets(2));
    expect(
      backend
          .sent('GET', '/courts')
          .single
          .url
          .queryParameters['sportsFacilityId'],
      '1',
    );
  });

  testWidgets('novi objekat je na vrhu liste i odmah odabran', (tester) async {
    backend.responses['POST /facilities'] = (_) => jsonResponse(
      facilityJson(9, 'Arena Centar', sports: const [], courtCount: 0),
      201,
    );
    backend.responses['GET /courts'] = (_) =>
        jsonResponse(pageJson(const []), 200);
    await pumpDesktopPage(tester, backend, const FacilityListPage());

    await tester.tap(find.text('Novi objekat'));
    await tester.pumpAndSettle();
    expect(
      backend.sent('GET', '/cities').last.url.queryParameters['isActive'],
      'true',
    );
    await fillFacilityForm(tester);
    await selectInDialog(tester, 0, 'Mostar');
    await tester.tap(find.text('Sačuvaj'));
    await tester.pumpAndSettle();

    expect(jsonDecode(backend.sent('POST', '/facilities').single.body), {
      'name': 'Arena Centar',
      'address': 'Zmaja od Bosne 44',
      'description': null,
      'phone': '033 123 456',
      'workingHours': 'Pon–Ned 08–22',
      'cityId': 11,
      'isActive': true,
    });
    expect(
      find.text('Sportski objekat Arena Centar je dodan.'),
      findsOneWidget,
    );
    final names = tester
        .widgetList<Text>(find.byType(Text))
        .map((text) => text.data)
        .toList();
    expect(
      names.indexOf('Arena Centar'),
      lessThan(names.indexOf('SC Neretva')),
    );
    expect(find.text('Tereni objekta: Arena Centar'), findsOneWidget);
    expect(
      find.text('Objekat još nema terena. Dodajte prvi teren.'),
      findsOneWidget,
    );
  });

  testWidgets('bez aktivnih gradova forma se ne otvara, a grad se dodaje iz '
      'modala', (tester) async {
    backend.responses['GET /cities'] = (_) =>
        jsonResponse(pageJson(const []), 200);
    backend.responses['POST /cities'] = (_) => jsonResponse({
      'id': 15,
      'name': 'Livno',
      'postalCode': '80101',
      'isActive': true,
    }, 201);
    await pumpDesktopPage(tester, backend, const FacilityListPage());

    await tester.tap(find.text('Novi objekat'));
    await tester.pumpAndSettle();
    expect(find.text('Nema aktivnih gradova'), findsOneWidget);
    expect(find.text('Novi objekat'), findsOneWidget, reason: 'samo dugme');

    await tester.tap(find.widgetWithText(FilledButton, 'Dodaj grad'));
    await tester.pumpAndSettle();
    await tester.enterText(dialogFields().at(0), 'Livno');
    await tester.enterText(dialogFields().at(1), '80101');
    await tester.tap(find.text('Sačuvaj'));
    await tester.pumpAndSettle();

    expect(
      find.text('Novi objekat'),
      findsNWidgets(2),
      reason: 'forma otvorena',
    );
    expect(
      find.descendant(of: find.byType(Dialog), matching: find.text('Livno')),
      findsOneWidget,
    );
  });

  testWidgets('greška grada iz backenda stoji ispod polja', (tester) async {
    backend.responses['POST /facilities'] = (_) => jsonResponse({
      'message': 'Podaci nisu ispravni.',
      'errors': {
        'cityId': ['Izabrani grad ne postoji ili nije aktivan.'],
      },
    }, 400);
    await pumpDesktopPage(tester, backend, const FacilityListPage());

    await tester.tap(find.text('Novi objekat'));
    await tester.pumpAndSettle();
    await fillFacilityForm(tester);
    await selectInDialog(tester, 0, 'Mostar');
    await tester.tap(find.text('Sačuvaj'));
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsOneWidget);
    expect(
      find.text('Izabrani grad ne postoji ili nije aktivan.'),
      findsOneWidget,
    );
  });

  testWidgets('izmjena nudi i grad koji više nije aktivan', (tester) async {
    backend.responses['GET /facilities'] = (_) => jsonResponse(
      pageJson([
        facilityJson(2, 'Dvorana Mejdan', cityId: 13, cityName: 'Tuzla'),
      ]),
      200,
    );
    backend.responses['PUT /facilities/2'] = (request) => jsonResponse(
      facilityJson(2, 'Dvorana Mejdan', cityId: 13, cityName: 'Tuzla'),
      200,
    );
    await pumpDesktopPage(tester, backend, const FacilityListPage());

    await tester.tap(find.text('Uredi'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byType(Dialog), matching: find.text('Tuzla')),
      findsOneWidget,
    );
    await tester.tap(find.text('Sačuvaj'));
    await tester.pumpAndSettle();

    final body = jsonDecode(backend.sent('PUT', '/facilities/2').single.body);
    expect(body['cityId'], 13);
    expect(body['isActive'], true);
    expect(body.containsKey('id'), isFalse);
  });

  testWidgets('brisanje objekta s terenima je onemogućeno uz razlog', (
    tester,
  ) async {
    await pumpDesktopPage(tester, backend, const FacilityListPage());

    expect(
      find.byTooltip(
        'Objekat ima terene (2). Prvo obrišite njegove terene ili ga '
        'deaktivirajte.',
      ),
      findsOneWidget,
    );
    final deletes = tester.widgetList<TextButton>(
      find.widgetWithText(TextButton, 'Obriši'),
    );
    expect(deletes.first.onPressed, isNull);
    expect(deletes.last.onPressed, isNotNull);
  });

  testWidgets('deaktivacija traži potvrdu, a poruka backenda ide u SnackBar', (
    tester,
  ) async {
    const message =
        'Objekat SC Neretva se ne može deaktivirati jer ima predstojeće '
        'potvrđene rezervacije (3). Prvo ih otkažite.';
    backend.responses['PUT /facilities/1'] = (_) =>
        jsonResponse({'message': message}, 400);
    await pumpDesktopPage(tester, backend, const FacilityListPage());

    await tester.tap(find.text('Deaktiviraj'));
    await tester.pumpAndSettle();
    expect(find.text('Deaktivacija: SC Neretva'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Deaktiviraj'));
    await tester.pumpAndSettle();

    expect(
      jsonDecode(backend.sent('PUT', '/facilities/1').single.body)['isActive'],
      false,
    );
    expect(find.text(message), findsOneWidget);
    expect(find.text('Aktivan'), findsOneWidget);
  });

  testWidgets('uzak prozor nema prekoračenja', (tester) async {
    await pumpDesktopPage(
      tester,
      backend,
      const FacilityListPage(),
      size: const Size(900, 1000),
    );
    await tester.tap(find.text('SC Neretva'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('deaktivacija jedinog zapisa zadnje stranice uz filter vraća na '
      'prethodnu', (tester) async {
    backend.responses['GET /facilities'] = (_) => jsonResponse({
      ...pageJson([facilityJson(1, 'SC Neretva')]),
      'totalCount': 21,
    }, 200);
    backend.responses['PUT /facilities/1'] = (_) => jsonResponse({
      ...facilityJson(1, 'SC Neretva'),
      'isActive': false,
    }, 200);
    await pumpDesktopPage(tester, backend, const FacilityListPage());
    await expectPreviousPageAfterDeactivation(tester, backend, '/facilities');
  });
}
