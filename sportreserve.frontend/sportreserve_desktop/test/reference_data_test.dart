import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';
import 'package:sportreserve_desktop/features/reference_data/presentation/reference_definition.dart';
import 'package:sportreserve_desktop/features/reference_data/presentation/reference_definitions.dart';
import 'package:sportreserve_desktop/features/reference_data/presentation/reference_list_page.dart';
import 'package:sportreserve_desktop/widgets/table_action.dart';

import 'support/auth_overrides.dart';
import 'support/facility_fixtures.dart';
import 'support/fake_backend.dart';

Map<String, Object?> _city(int id, String name, String postalCode) => {
  'id': id,
  'name': name,
  'postalCode': postalCode,
  'isActive': true,
};

Future<void> _pumpPage<T extends ReferenceRecord>(
  WidgetTester tester,
  FakeBackend backend,
  ReferenceDefinition<T> definition,
) async {
  tester.view.physicalSize = const Size(1600, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: authOverrides(
        storage: MemorySessionStorage(),
        handler: backend.handle,
      ),
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: appLocale,
        supportedLocales: const [appLocale],
        localizationsDelegates: appLocalizationsDelegates,
        home: Scaffold(body: ReferenceListPage<T>(definition: definition)),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(initializeAppFormatting);

  late FakeBackend backend;

  setUp(() {
    backend = FakeBackend()
      ..responses['GET /cities'] = (_) => jsonResponse(
        pageJson([
          _city(11, 'Mostar', '88000'),
          _city(12, 'Sarajevo', '71000'),
        ]),
        200,
      );
  });

  testWidgets('lista gradova se učitava sa stranicom i bez ID-eva', (
    tester,
  ) async {
    await _pumpPage(tester, backend, citiesDefinition);

    final query = backend.sent('GET', '/cities').single.url.queryParameters;
    expect(query, {'page': '1', 'pageSize': '20'});
    expect(find.text('Mostar'), findsOneWidget);
    expect(find.text('88000'), findsOneWidget);
    expect(find.text('Prikazano 1–2 od 2'), findsOneWidget);
    expect(find.text('11'), findsNothing);
    expect(find.text('12'), findsNothing);
  });

  testWidgets('pretraga i filter statusa idu u query', (tester) async {
    await _pumpPage(tester, backend, citiesDefinition);

    await tester.enterText(find.byType(TextFormField).first, ' Mos ');
    await tester.tap(find.text('Traži'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Svi statusi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Neaktivni').last);
    await tester.pumpAndSettle();

    final queries = backend
        .sent('GET', '/cities')
        .map((r) => r.url.queryParameters)
        .toList();
    expect(queries[1], {'page': '1', 'pageSize': '20', 'fts': 'Mos'});
    expect(queries[2], {
      'page': '1',
      'pageSize': '20',
      'fts': 'Mos',
      'isActive': 'false',
    });
  });

  testWidgets('novi grad je prvi red, uz konkretnu poruku', (tester) async {
    backend.responses['POST /cities'] = (_) =>
        jsonResponse(_city(13, 'Livno', '80101'), 201);
    await _pumpPage(tester, backend, citiesDefinition);

    await tester.tap(find.text('Novi grad'));
    await tester.pumpAndSettle();
    final fields = find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(fields.at(0), 'Livno');
    await tester.enterText(fields.at(1), '80101');
    await tester.tap(find.text('Sačuvaj'));
    await tester.pumpAndSettle();

    expect(jsonDecode(backend.sent('POST', '/cities').single.body), {
      'name': 'Livno',
      'postalCode': '80101',
      'isActive': true,
    });
    expect(find.text('Grad Livno je dodan.'), findsOneWidget);
    // Backend sortira po nazivu (Livno, Mostar, Sarajevo); sačuvani zapis je ipak prvi.
    final names = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data)
        .where((name) => ['Livno', 'Mostar', 'Sarajevo'].contains(name))
        .toList();
    expect(names.first, 'Livno');
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('prazan naziv je greška ispod polja i ne šalje se', (
    tester,
  ) async {
    await _pumpPage(tester, backend, citiesDefinition);

    await tester.tap(find.text('Novi grad'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sačuvaj'));
    await tester.pumpAndSettle();

    expect(find.text('Naziv je obavezan.'), findsOneWidget);
    expect(find.text('Poštanski broj je obavezan.'), findsOneWidget);
    expect(backend.sent('POST', '/cities'), isEmpty);
  });

  testWidgets('duplikat naziva prikazuje poruku backenda ispod polja', (
    tester,
  ) async {
    backend.responses['POST /cities'] = (_) => jsonResponse({
      'message': 'Poslani podaci nisu ispravni.',
      'errors': {
        'name': ['Grad Mostar već postoji.'],
      },
    }, 400);
    await _pumpPage(tester, backend, citiesDefinition);

    await tester.tap(find.text('Novi grad'));
    await tester.pumpAndSettle();
    final fields = find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(fields.at(0), 'Mostar');
    await tester.enterText(fields.at(1), '88000');
    await tester.tap(find.text('Sačuvaj'));
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsOneWidget);
    expect(
      find.descendant(
        of: fields.at(0),
        matching: find.text('Grad Mostar već postoji.'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('izmjena jednog polja šalje cijeli zapis', (tester) async {
    backend.responses['PUT /cities/11'] = (_) =>
        jsonResponse(_city(11, 'Mostar', '88104'), 200);
    await _pumpPage(tester, backend, citiesDefinition);

    await tester.tap(find.text('Uredi').first);
    await tester.pumpAndSettle();
    expect(find.text('Uredi: Mostar'), findsOneWidget);
    final postalCode = find
        .descendant(
          of: find.byType(Dialog),
          matching: find.byType(TextFormField),
        )
        .at(1);
    await tester.enterText(postalCode, '88104');
    await tester.tap(find.text('Sačuvaj'));
    await tester.pumpAndSettle();

    expect(jsonDecode(backend.sent('PUT', '/cities/11').single.body), {
      'name': 'Mostar',
      'postalCode': '88104',
      'isActive': true,
    });
    expect(find.text('Grad Mostar je izmijenjen.'), findsOneWidget);
    expect(find.text('88104'), findsOneWidget);
  });

  testWidgets('deaktivacija traži potvrdu, a "Odustani" ništa ne šalje', (
    tester,
  ) async {
    backend.responses['PUT /cities/11'] = (request) =>
        jsonResponse({..._city(11, 'Mostar', '88000'), 'isActive': false}, 200);
    await _pumpPage(tester, backend, citiesDefinition);

    await tester.tap(find.text('Deaktiviraj').first);
    await tester.pumpAndSettle();
    expect(find.text('Deaktivacija: Mostar'), findsOneWidget);
    await tester.tap(find.text('Odustani'));
    await tester.pumpAndSettle();
    expect(backend.sent('PUT', '/cities/11'), isEmpty);

    await tester.tap(find.text('Deaktiviraj').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Deaktiviraj'));
    await tester.pumpAndSettle();

    expect(
      jsonDecode(backend.sent('PUT', '/cities/11').single.body)['isActive'],
      isFalse,
    );
    expect(find.text('Grad Mostar je deaktiviran.'), findsOneWidget);
  });

  testWidgets('brisanje zapisa u upotrebi prikazuje poruku backenda', (
    tester,
  ) async {
    const inUse =
        'Grad se ne može obrisati jer ga koriste: sportski objekti. '
        'Možete ga deaktivirati.';
    backend.responses['DELETE /cities/11'] = (_) =>
        jsonResponse({'message': inUse}, 400);
    await _pumpPage(tester, backend, citiesDefinition);

    await tester.tap(find.text('Obriši').first);
    await tester.pumpAndSettle();
    expect(find.text('Brisanje: Mostar'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Obriši'));
    await tester.pumpAndSettle();

    expect(backend.sent('DELETE', '/cities/11'), hasLength(1));
    expect(find.text(inUse), findsOneWidget);
    expect(find.text('Mostar'), findsOneWidget);
  });

  testWidgets('sistemski status se ne nudi za brisanje ni deaktivaciju', (
    tester,
  ) async {
    backend.responses['GET /reservation-statuses'] = (_) => jsonResponse(
      pageJson([
        {
          'id': 4,
          'name': 'Otkazana',
          'code': 'Cancelled',
          'description': null,
          'color': '#B91C1C',
          'countsTowardsValue': false,
          'isSystem': true,
          'isActive': true,
        },
      ]),
      200,
    );
    // Sistemski zapis i kad se koristi zadržava svoj razlog.
    backend.responses['GET /reservation-statuses/used-ids'] = (_) =>
        jsonResponse([4], 200);
    await _pumpPage(tester, backend, reservationStatusesDefinition);

    expect(find.text('#B91C1C'), findsOneWidget);
    expect(
      find.byTooltip('Sistemski status se ne može obrisati.'),
      findsOneWidget,
    );
    expect(
      find.byTooltip('Sistemski status se ne može deaktivirati.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Obriši'));
    await tester.pumpAndSettle();
    expect(find.text('Brisanje: Otkazana'), findsNothing);

    await tester.tap(find.text('Uredi'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Status otkazane rezervacije se ne može uračunati u vrijednost.',
      ),
      findsOneWidget,
    );
    final counts = tester.widget<SwitchListTile>(
      find.widgetWithText(SwitchListTile, 'Uračunava se u vrijednost'),
    );
    expect(counts.onChanged, isNull);
  });

  testWidgets('izmjena nema prekidač statusa, a novi zapis ga ima', (
    tester,
  ) async {
    await _pumpPage(tester, backend, citiesDefinition);
    final activeSwitch = find.descendant(
      of: find.byType(Dialog),
      matching: find.widgetWithText(SwitchListTile, 'Aktivan'),
    );

    await tester.tap(find.text('Uredi').first);
    await tester.pumpAndSettle();
    expect(activeSwitch, findsNothing);
    await tester.tap(find.byTooltip('Zatvori'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Novi grad'));
    await tester.pumpAndSettle();
    expect(activeSwitch, findsOneWidget);
  });

  testWidgets('sistemska rola se ne može urediti, uz razlog', (tester) async {
    backend.responses['GET /roles'] = (_) => jsonResponse(
      pageJson([
        {'id': 1, 'name': 'Administrator', 'isSystem': true, 'isActive': true},
      ]),
      200,
    );
    await _pumpPage(tester, backend, rolesDefinition);

    expect(
      find.byTooltip('Sistemskoj roli se ne može promijeniti naziv.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Uredi'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('prikačen novi zapis ne povećava stranicu preko 20 redova', (
    tester,
  ) async {
    final cities = [
      for (var i = 0; i < 20; i++) _city(100 + i, 'Grad $i', '7${i}000'),
    ];
    backend.responses['GET /cities'] = (_) =>
        jsonResponse({...pageJson(cities), 'totalCount': 25}, 200);
    backend.responses['POST /cities'] = (_) =>
        jsonResponse(_city(200, 'Zvornik', '75400'), 201);
    await _pumpPage(tester, backend, citiesDefinition);

    await tester.tap(find.text('Novi grad'));
    await tester.pumpAndSettle();
    final fields = find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(fields.at(0), 'Zvornik');
    await tester.enterText(fields.at(1), '75400');
    await tester.tap(find.text('Sačuvaj'));
    await tester.pumpAndSettle();

    expect(find.text('Zvornik'), findsOneWidget);
    expect(find.text('Grad 19'), findsNothing);
    expect(find.text('Uredi'), findsNWidgets(20));
    expect(find.text('Prikazano 1–20 od 25'), findsOneWidget);
  });

  testWidgets('dok brisanje traje, akcije redova su onemogućene', (
    tester,
  ) async {
    final pending = Completer<http.Response>();
    backend.responses['DELETE /cities/11'] = (_) => pending.future;
    await _pumpPage(tester, backend, citiesDefinition);
    TextButton deleteSarajevo() => tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'Obriši').last,
    );

    await tester.tap(find.text('Obriši').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Obriši'));
    await tester.pump();
    expect(deleteSarajevo().onPressed, isNull);

    pending.complete(http.Response('', 204));
    await tester.pumpAndSettle();
    expect(find.text('Grad Mostar je obrisan.'), findsOneWidget);
    expect(deleteSarajevo().onPressed, isNotNull);
  });

  testWidgets('grad u upotrebi se ne može obrisati, uz razlog', (tester) async {
    backend.responses['GET /cities/used-ids'] = (_) => jsonResponse([11], 200);
    await _pumpPage(tester, backend, citiesDefinition);

    expect(find.byTooltip(TableAction.inUseReason), findsOneWidget);
    await tester.tap(find.text('Obriši').first);
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);

    await tester.tap(find.text('Obriši').last);
    await tester.pumpAndSettle();
    expect(find.text('Brisanje: Sarajevo'), findsOneWidget);
  });

  testWidgets('deaktivacija jedinog zapisa zadnje stranice uz filter vraća na '
      'prethodnu', (tester) async {
    backend.responses['GET /cities'] = (_) => jsonResponse({
      ...pageJson([_city(11, 'Mostar', '88000')]),
      'totalCount': 21,
    }, 200);
    backend.responses['PUT /cities/11'] = (_) =>
        jsonResponse({..._city(11, 'Mostar', '88000'), 'isActive': false}, 200);
    await _pumpPage(tester, backend, citiesDefinition);
    await expectPreviousPageAfterDeactivation(tester, backend, '/cities');
  });
}
