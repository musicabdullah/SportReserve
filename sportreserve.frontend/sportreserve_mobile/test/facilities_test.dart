import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';
import 'package:sportreserve_mobile/app.dart';
import 'package:sportreserve_mobile/features/facilities/presentation/facility_card.dart';
import 'package:sportreserve_mobile/route_paths.dart';
import 'package:sportreserve_mobile/router.dart';

import 'support/auth_overrides.dart';
import 'support/facility_fixtures.dart';
import 'support/fake_backend.dart';

const _listPath = '/facilities/public';
const _detailsPath = '/facilities/public/1';

Future<void> _pumpHome(WidgetTester tester, FakeBackend backend) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: authOverrides(
        storage: MemorySessionStorage(validToken()),
        handler: backend.handle,
      ),
      child: const MobileApp(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openDetails(WidgetTester tester, FakeBackend backend) async {
  await _pumpHome(tester, backend);
  await tester.tap(find.text('SC Neretva'));
  await tester.pumpAndSettle();
}

/// Bira [option] u padajućem filteru s rednim brojem [index] (0 je grad, 1 cijena).
Future<void> _selectFilter(
  WidgetTester tester,
  int index,
  String option,
) async {
  await tester.tap(find.byType(DropdownButtonFormField<int?>).at(index));
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

List<Map<String, String>> _listQueries(FakeBackend backend) => [
  for (final request in backend.sent('GET', _listPath))
    request.url.queryParameters,
];

/// Backend s [total] objekata, koji vraća traženu stranicu.
FakeBackend _pagedBackend(int total) =>
    homeBackend()
      ..responses['GET $_listPath'] = (request) {
        final query = request.url.queryParameters;
        final page = int.parse(query['page']!);
        final pageSize = int.parse(query['pageSize']!);
        return jsonResponse({
          'items': [
            for (
              var id = (page - 1) * pageSize + 1;
              id <= page * pageSize && id <= total;
              id++
            )
              facilityJson(id, 'Objekat $id'),
          ],
          'totalCount': total,
          'page': page,
          'pageSize': pageSize,
        }, 200);
      };

Future<void> _scrollToEnd(WidgetTester tester) async {
  await tester.drag(find.byType(CustomScrollView), const Offset(0, -4000));
  await tester.pumpAndSettle();
}

String _location(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MaterialApp)))
        .read(routerProvider)
        .state
        .uri
        .toString();

void main() {
  setUpAll(initializeAppFormatting);

  test('množina broja terena', () {
    expect(FacilityCard.courtCountLabel(1), '1 teren');
    expect(FacilityCard.courtCountLabel(3), '3 terena');
    expect(FacilityCard.courtCountLabel(11), '11 terena');
    expect(FacilityCard.courtCountLabel(21), '21 teren');
  });

  group('početni ekran', () {
    testWidgets('kartica prikazuje podatke objekta', (tester) async {
      await _pumpHome(tester, homeBackend());

      final card = find.byType(FacilityCard);
      for (final text in [
        'SN',
        'SC Neretva',
        'Mostar · Bulevar 12',
        'Košarka',
        'Mali fudbal',
        '3 terena',
        'od 30,00 KM / termin',
      ]) {
        expect(
          find.descendant(of: card, matching: find.text(text)),
          findsOneWidget,
          reason: text,
        );
      }
      expect(find.text('Sportski objekti (1)'), findsOneWidget);
    });

    testWidgets('prvi zahtjev nema filtera', (tester) async {
      final backend = homeBackend();
      await _pumpHome(tester, backend);

      expect(_listQueries(backend), [
        {'page': '1', 'pageSize': '10', 'sortBy': 'Name'},
      ]);
    });

    testWidgets('filteri i sort stižu serveru zajedno', (tester) async {
      final backend = homeBackend();
      await _pumpHome(tester, backend);

      await _selectFilter(tester, 0, 'Mostar');
      await _selectFilter(tester, 1, '40,00 KM');
      await tester.tap(find.widgetWithText(ChoiceChip, 'Tenis'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sortiraj: naziv'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('cijena'));
      await tester.pumpAndSettle();

      expect(find.text('Sortiraj: cijena'), findsOneWidget);
      expect(_listQueries(backend).last, {
        'page': '1',
        'pageSize': '10',
        'sortBy': 'Price',
        'cityId': '11',
        'sportId': '22',
        'maxPrice': '40',
      });

      await tester.tap(find.widgetWithText(ChoiceChip, 'Svi sportovi'));
      await tester.pumpAndSettle();
      expect(_listQueries(backend).last, isNot(contains('sportId')));
    });

    testWidgets('izbor iste vrijednosti filtera ne ponavlja zahtjev', (
      tester,
    ) async {
      final backend = homeBackend();
      await _pumpHome(tester, backend);

      await _selectFilter(tester, 0, 'Svi gradovi');
      await _selectFilter(tester, 1, 'Sve cijene');
      await tester.tap(find.widgetWithText(ChoiceChip, 'Svi sportovi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sortiraj: naziv'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('naziv'));
      await tester.pumpAndSettle();

      expect(_listQueries(backend), hasLength(1));
    });

    testWidgets('kucanje šalje jedan zahtjev s cijelim tekstom', (
      tester,
    ) async {
      final backend = homeBackend();
      await _pumpHome(tester, backend);

      for (final text in ['N', 'Ne', 'Neretva ']) {
        await tester.enterText(find.byType(TextField), text);
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      expect(_listQueries(backend), hasLength(2));
      expect(_listQueries(backend).last['fts'], 'Neretva');

      // Tipka pretrage uz isti tekst ne ponavlja zahtjev.
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(_listQueries(backend), hasLength(2));
    });

    testWidgets('skrolanje učita sljedeću stranicu jednom', (tester) async {
      final backend = _pagedBackend(13);
      await _pumpHome(tester, backend);
      expect(find.text('Sportski objekti (13)'), findsOneWidget);
      expect(_listQueries(backend), hasLength(1));

      await _scrollToEnd(tester);
      await _scrollToEnd(tester);

      expect(find.text('Objekat 13'), findsOneWidget);
      expect(_listQueries(backend).map((query) => query['page']), ['1', '2']);
    });

    testWidgets('skrolanje gore-dolje ne traži ponovo stranicu koja stiže', (
      tester,
    ) async {
      final backend = _pagedBackend(13);
      final respond = backend.responses['GET $_listPath']!;
      final arrived = Completer<void>();
      backend.responses['GET $_listPath'] = (request) async {
        if (request.url.queryParameters['page'] == '2') await arrived.future;
        return respond(request);
      };
      await _pumpHome(tester, backend);

      // Indikator se vrti dok stranica stiže, pa pumpAndSettle ovdje ne bi završio.
      for (final offset in [-4000.0, 4000.0, -4000.0]) {
        await tester.drag(find.byType(CustomScrollView), Offset(0, offset));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(
          find.byType(CircularProgressIndicator),
          offset < 0 ? findsOneWidget : findsNothing,
        );
      }
      arrived.complete();
      await tester.pumpAndSettle();
      await _scrollToEnd(tester);

      expect(find.text('Objekat 13'), findsOneWidget);
      expect(_listQueries(backend).map((query) => query['page']), ['1', '2']);
    });

    testWidgets('greška sljedeće stranice ostavlja učitane kartice', (
      tester,
    ) async {
      final backend = _pagedBackend(13);
      final respond = backend.responses['GET $_listPath']!;
      var fail = true;
      backend.responses['GET $_listPath'] = (request) =>
          fail && request.url.queryParameters['page'] == '2'
          ? jsonResponse({'message': 'Greška na serveru.'}, 500)
          : respond(request);
      await _pumpHome(tester, backend);

      await _scrollToEnd(tester);
      expect(find.text('Greška na serveru.'), findsOneWidget);
      expect(find.text('Objekat 10'), findsOneWidget);

      // Poruka je viša od indikatora, pa dugme treba dovući na ekran.
      await _scrollToEnd(tester);
      fail = false;
      await tester.tap(find.text('Pokušaj ponovo'));
      await tester.pumpAndSettle();
      await _scrollToEnd(tester);

      expect(find.text('Objekat 13'), findsOneWidget);
      expect(_listQueries(backend).map((query) => query['page']), [
        '1',
        '2',
        '2',
      ]);
    });

    testWidgets('zakašnjeli odgovor starog filtera ne prepiše novi', (
      tester,
    ) async {
      final backend = homeBackend();
      await _pumpHome(tester, backend);
      final slow = Completer<http.Response>();
      backend.responses['GET $_listPath'] = (request) =>
          request.url.queryParameters['sportId'] == '21'
          ? slow.future
          : jsonResponse(pageJson([facilityJson(2, 'Tenis klub Hum')]), 200);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Košarka'));
      await tester.pump();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Tenis'));
      await tester.pumpAndSettle();
      slow.complete(
        jsonResponse(pageJson([facilityJson(3, 'Dvorana Mejdan')]), 200),
      );
      await tester.pumpAndSettle();

      expect(find.text('Tenis klub Hum'), findsOneWidget);
      expect(find.text('Dvorana Mejdan'), findsNothing);
    });

    testWidgets('prazna lista ima svoju poruku', (tester) async {
      await _pumpHome(tester, _pagedBackend(0));

      expect(
        find.text('Nema objekata za izabranu pretragu i filtere.'),
        findsOneWidget,
      );
      expect(find.text('Sportski objekti (0)'), findsOneWidget);
    });

    testWidgets('greška prve stranice se može ponoviti', (tester) async {
      final backend = homeBackend();
      final respond = backend.responses['GET $_listPath']!;
      backend.responses['GET $_listPath'] = (_) =>
          jsonResponse({'message': 'Greška na serveru.'}, 500);
      await _pumpHome(tester, backend);
      expect(find.text('Greška na serveru.'), findsOneWidget);

      backend.responses['GET $_listPath'] = respond;
      await tester.tap(find.text('Pokušaj ponovo'));
      await tester.pumpAndSettle();
      expect(find.byType(FacilityCard), findsOneWidget);
    });

    testWidgets('greška šifarnika filtera se može ponoviti', (tester) async {
      final backend = homeBackend();
      final respond = backend.responses['GET /cities']!;
      backend.responses['GET /cities'] = (_) =>
          jsonResponse({'message': 'Greška na serveru.'}, 500);
      await _pumpHome(tester, backend);
      expect(find.text('Greška na serveru.'), findsOneWidget);

      backend.responses['GET /cities'] = respond;
      await tester.tap(find.text('Pokušaj ponovo'));
      await tester.pumpAndSettle();
      expect(find.byType(FacilityCard), findsOneWidget);
      await _selectFilter(tester, 0, 'Sarajevo');
      expect(_listQueries(backend).last['cityId'], '12');
    });
  });

  group('detalji objekta', () {
    FakeBackend detailsBackend([Map<String, Object?>? details]) =>
        homeBackend()
          ..responses['GET $_detailsPath'] = (_) =>
              jsonResponse(details ?? facilityDetailsJson(), 200);

    testWidgets('prikazuju podatke, sportove i terene', (tester) async {
      final backend = detailsBackend();
      await _openDetails(tester, backend);

      for (final text in [
        'Detalji objekta',
        'SC Neretva',
        'Mostar · Bulevar 12',
        '08:00 – 23:00',
        '036 555 120',
        'Tereni sa svlačionicama.',
        // Dva terena za mali fudbal, a sport je naveden jednom.
        'Mali fudbal',
        'Košarka',
        'TERENI (3)',
        'Teren B · Košarka',
        '50,00 KM',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(
        find.text('Umjetna trava · do 10 igrača · 60 min'),
        findsNWidgets(3),
      );
      expect(find.byType(NavigationBar), findsNothing);
      expect(backend.sent('GET', _detailsPath), hasLength(1));
    });

    testWidgets('bez opisa nema ni labele', (tester) async {
      await _openDetails(
        tester,
        detailsBackend(facilityDetailsJson(description: null)),
      );

      expect(find.text('Kontakt'), findsOneWidget);
      expect(find.text('Opis'), findsNothing);
    });

    testWidgets('Back vraća listu s istim filterom, bez novog zahtjeva', (
      tester,
    ) async {
      final backend = detailsBackend();
      await _pumpHome(tester, backend);
      await _selectFilter(tester, 0, 'Mostar');
      final sent = _listQueries(backend).length;

      await tester.tap(find.text('SC Neretva'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      expect(find.byType(FacilityCard), findsOneWidget);
      expect(find.text('Mostar'), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(_listQueries(backend), hasLength(sent));
    });

    testWidgets('teren i dugme vode na termine', (tester) async {
      final backend = detailsBackend();
      for (final courtId in [101, 102]) {
        backend.responses['GET /courts/$courtId/slots'] = (_) =>
            jsonResponse(<Object?>[], 200);
      }
      await _openDetails(tester, backend);

      await tester.tap(find.text('Teren B · Košarka'));
      await tester.pumpAndSettle();
      expect(find.text('Slobodni termini'), findsOneWidget);
      expect(_location(tester), facilitySlotsPath(1, courtId: 102));

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pogledaj slobodne termine'));
      await tester.pumpAndSettle();
      expect(find.text('Slobodni termini'), findsOneWidget);
      expect(_location(tester), facilitySlotsPath(1));
    });

    testWidgets('nepostojeći objekat prikazuje poruku backenda', (
      tester,
    ) async {
      final backend = homeBackend()
        ..responses['GET $_detailsPath'] = (_) =>
            jsonResponse({'message': 'Objekat ne postoji.'}, 404);
      await _openDetails(tester, backend);

      expect(find.text('Objekat ne postoji.'), findsOneWidget);
      expect(find.byType(BackButton), findsOneWidget);
      expect(backend.sent('GET', _detailsPath), hasLength(1));
    });

    testWidgets('istekla sesija vodi na prijavu', (tester) async {
      final backend = homeBackend()
        ..responses['GET $_detailsPath'] = (_) => http.Response('', 401);
      await _openDetails(tester, backend);

      expect(find.widgetWithText(FilledButton, 'Prijava'), findsOneWidget);
      expect(find.text('Detalji objekta'), findsNothing);
    });
  });
}
