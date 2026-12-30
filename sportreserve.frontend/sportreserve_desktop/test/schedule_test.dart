import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';
import 'package:sportreserve_desktop/features/schedule/data/local_time.dart';
import 'package:sportreserve_desktop/features/schedule/presentation/schedule_blocks_page.dart';
import 'package:sportreserve_desktop/widgets/table_action.dart';

import 'support/auth_overrides.dart';
import 'support/facility_fixtures.dart';
import 'support/fake_backend.dart';
import 'support/schedule_fixtures.dart';

void main() {
  setUpAll(initializeAppFormatting);

  late FakeBackend backend;

  setUp(() {
    backend = FakeBackend();
    backend.responses['GET /facilities'] = (_) => jsonResponse(
      pageJson([facilityJson(1, 'SC Neretva'), facilityJson(2, 'Arena')]),
      200,
    );
    backend.responses['GET /courts'] = (request) =>
        request.url.queryParameters['sportsFacilityId'] == '1'
        ? jsonResponse(pageJson([courtJson(5, 'Teren A')]), 200)
        : jsonResponse(
            pageJson([courtJson(8, 'Dvorana', facilityId: 2, active: false)]),
            200,
          );
    backend.responses['GET /court-schedules'] = (_) =>
        jsonResponse(pageJson([scheduleJson(1)]), 200);
    backend.responses['GET /court-blocks'] = (_) =>
        jsonResponse(pageJson(const []), 200);
    backend.responses['GET /block-reasons'] = (_) =>
        jsonResponse(pageJson([referenceJson(61, 'Održavanje')]), 200);
  });

  Future<void> openSchedule(WidgetTester tester) async {
    await pumpDesktopPage(tester, backend, const ScheduleBlocksPage());
    await selectOnPage(tester, 0, 'SC Neretva');
    await selectOnPage(tester, 1, 'Teren A');
  }

  Future<void> openBlocks(WidgetTester tester) async {
    await pumpDesktopPage(tester, backend, const ScheduleBlocksPage());
    await tester.tap(find.text('Blokade'));
    await tester.pumpAndSettle();
  }

  group('raspored', () {
    testWidgets('izabran teren prikazuje intervale po danima od ponedjeljka', (
      tester,
    ) async {
      await pumpDesktopPage(tester, backend, const ScheduleBlocksPage());
      expect(
        find.text('Izaberite objekat i teren da vidite raspored.'),
        findsOneWidget,
      );

      await selectOnPage(tester, 0, 'SC Neretva');
      await selectOnPage(tester, 1, 'Teren A');

      final query = backend
          .sent('GET', '/court-schedules')
          .single
          .url
          .queryParameters;
      expect(query['courtId'], '5');
      expect(find.text('08:00–10:00'), findsOneWidget);
      expect(find.text('Neradni dan'), findsNWidgets(6));
      final monday = tester.getCenter(find.text('Ponedjeljak')).dx;
      expect(monday, lessThan(tester.getCenter(find.text('Utorak')).dx));
      expect(
        (tester.getCenter(find.text('08:00–10:00')).dx - monday).abs(),
        lessThan(tester.getCenter(find.text('Utorak')).dx - monday),
        reason: 'interval je u koloni ponedjeljka',
      );
    });

    testWidgets('promjena objekta prazni izbor terena i raspored', (
      tester,
    ) async {
      await openSchedule(tester);
      expect(find.text('08:00–10:00'), findsOneWidget);

      await selectOnPage(tester, 0, 'Arena');

      expect(find.text('08:00–10:00'), findsNothing);
      expect(
        find.text('Izaberite objekat i teren da vidite raspored.'),
        findsOneWidget,
      );
      await tester.tap(pageDropdowns().at(1));
      await tester.pumpAndSettle();
      expect(find.text('Dvorana (neaktivan)'), findsWidgets);
    });

    testWidgets('preklapanje stoji ispod polja "Od", pa ispravan interval '
        'zatvara formu', (tester) async {
      const overlap =
          'Interval se preklapa s postojećim intervalom 08:00–10:00 '
          '(ponedjeljak).';
      backend.responses['POST /court-schedules'] = (_) => jsonResponse({
        'message': 'Podaci nisu ispravni.',
        'errors': {
          'startTime': [overlap],
        },
      }, 400);
      await openSchedule(tester);

      await tester.tap(find.text('Dodaj').first);
      await tester.pumpAndSettle();
      await acceptTimePicker(tester, 0);
      await acceptTimePicker(tester, 1);
      expect(find.text('08:00'), findsOneWidget);
      expect(find.text('09:00'), findsOneWidget);
      await tester.tap(find.text('Sačuvaj'));
      await tester.pumpAndSettle();

      expect(jsonDecode(backend.sent('POST', '/court-schedules').single.body), {
        'courtId': 5,
        'dayOfWeek': 'Monday',
        'startTime': '08:00:00',
        'endTime': '09:00:00',
      });
      expect(find.text(overlap), findsOneWidget);
      expect(find.byType(Dialog), findsOneWidget);

      backend.responses['POST /court-schedules'] = (_) => jsonResponse(
        scheduleJson(2, start: '08:00:00', end: '09:00:00'),
        201,
      );
      // Greška servera ostaje dok se polje ne promijeni, kao u ostalim formama.
      await acceptTimePicker(tester, 0);
      expect(find.text(overlap), findsNothing);
      await tester.tap(find.text('Sačuvaj'));
      await tester.pumpAndSettle();

      expect(find.byType(Dialog), findsNothing);
      expect(
        find.text('Interval ponedjeljak 08:00–09:00 je dodan.'),
        findsOneWidget,
      );
      expect(backend.sent('GET', '/court-schedules'), hasLength(2));
    });

    testWidgets('forma bez vremena se ne šalje', (tester) async {
      await openSchedule(tester);

      await tester.tap(find.text('Novi interval'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sačuvaj'));
      await tester.pumpAndSettle();

      expect(find.text('Dan u sedmici je obavezan.'), findsOneWidget);
      expect(find.text('Vrijeme početka je obavezno.'), findsOneWidget);
      expect(find.text('Vrijeme kraja je obavezno.'), findsOneWidget);
      expect(backend.sent('POST', '/court-schedules'), isEmpty);
    });

    testWidgets('brisanje intervala traži potvrdu', (tester) async {
      backend.responses['DELETE /court-schedules/1'] = (_) =>
          jsonResponse(null, 204);
      await openSchedule(tester);

      await tester.tap(find.byTooltip('Obriši interval'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Odustani'));
      await tester.pumpAndSettle();
      expect(backend.sent('DELETE', '/court-schedules/1'), isEmpty);

      await tester.tap(find.byTooltip('Obriši interval'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Obriši'));
      await tester.pumpAndSettle();
      expect(backend.sent('DELETE', '/court-schedules/1'), hasLength(1));
      expect(
        find.text('Interval ponedjeljak 08:00–10:00 je obrisan.'),
        findsOneWidget,
      );
    });
  });

  group('blokade', () {
    testWidgets('filteri šalju objekat, teren i period', (tester) async {
      await openBlocks(tester);

      await selectOnPage(tester, 0, 'SC Neretva');
      expect(
        backend.sent('GET', '/court-blocks').last.url.queryParameters,
        containsPair('sportsFacilityId', '1'),
      );
      await selectOnPage(tester, 1, 'Teren A');
      await acceptDatePicker(tester, 0);

      final query = backend
          .sent('GET', '/court-blocks')
          .last
          .url
          .queryParameters;
      expect(query['sportsFacilityId'], '1');
      expect(query['courtId'], '5');
      expect(query['dateFrom'], dateJson(today()));
      expect(query.containsKey('dateTo'), isFalse);
    });

    testWidgets('blokada iz prošlog dana se ne mijenja ni uklanja', (
      tester,
    ) async {
      final now = today();
      backend.responses['GET /court-blocks'] = (_) => jsonResponse(
        pageJson([
          blockJson(1, date: now.add(const Duration(days: 2))),
          blockJson(2, date: now.subtract(const Duration(days: 1))),
        ]),
        200,
      );
      await openBlocks(tester);

      final actions = tester
          .widgetList<TableAction>(find.byType(TableAction))
          .toList();
      expect(actions.map((a) => a.disabledReason), [
        null,
        null,
        'Blokada koja je već počela se ne može mijenjati.',
        'Blokada koja je već počela se ne može ukloniti.',
      ]);
    });

    testWidgets('blokada preko rezervacija prikazuje pogođene rezervacije, a '
        'forma ostaje otvorena', (tester) async {
      backend.responses['POST /court-blocks'] = (_) => jsonResponse({
        'message':
            'Blokada se preklapa s aktivnim rezervacijama (1). Prvo ih '
            'otkažite, pa ponovo sačuvajte blokadu.',
        'reservations': [
          {
            'reservationNumber': 'R-2026-00042',
            'userFullName': 'Amar Hodžić',
            'startUtc': '2026-12-28T07:00:00Z',
            'endUtc': '2026-12-28T08:00:00Z',
          },
        ],
      }, 409);
      await openBlocks(tester);

      await tester.tap(find.widgetWithText(FilledButton, 'Nova blokada'));
      await tester.pumpAndSettle();
      await selectInDialog(tester, 0, 'SC Neretva');
      await selectInDialog(tester, 1, 'Teren A');
      await acceptDatePicker(tester, 0);
      await acceptTimePicker(tester, 0);
      await acceptTimePicker(tester, 1);
      await selectInDialog(tester, 2, 'Održavanje');
      await tester.tap(find.text('Sačuvaj'));
      await tester.pumpAndSettle();

      expect(jsonDecode(backend.sent('POST', '/court-blocks').single.body), {
        'courtId': 5,
        'date': dateJson(today()),
        'startTime': '08:00:00',
        'endTime': '09:00:00',
        'blockReasonId': 61,
        'note': null,
      });
      expect(find.text('Blokada nije sačuvana'), findsOneWidget);
      expect(find.text('R-2026-00042'), findsOneWidget);
      expect(find.textContaining('Amar Hodžić'), findsOneWidget);
      expect(
        find.textContaining('Rezervacija na čekanju se ne otkazuje ručno'),
        findsOneWidget,
      );

      await tester.tap(find.widgetWithText(OutlinedButton, 'Zatvori'));
      await tester.pumpAndSettle();
      expect(find.text('Blokada nije sačuvana'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.text('Nova blokada'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('"Otvori rezervacije" vodi na rezervacije objekta, terena i '
        'dana blokade', (tester) async {
      backend.responses['POST /court-blocks'] = (_) => jsonResponse({
        'message': 'Blokada se preklapa s aktivnim rezervacijama (1).',
        'reservations': [
          {
            'reservationNumber': 'R-2026-00042',
            'userFullName': 'Amar Hodžić',
            'startUtc': '2026-12-28T07:00:00Z',
            'endUtc': '2026-12-28T08:00:00Z',
          },
        ],
      }, 409);
      final router = GoRouter(
        initialLocation: '/schedule',
        routes: [
          GoRoute(
            path: '/schedule',
            builder: (_, _) => const Scaffold(body: ScheduleBlocksPage()),
          ),
          GoRoute(
            path: '/reservations',
            builder: (_, state) => Text('Ruta: ${state.uri}'),
          ),
        ],
      );
      addTearDown(router.dispose);
      tester.view.physicalSize = const Size(2400, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: authOverrides(
            storage: MemorySessionStorage(),
            handler: backend.handle,
          ),
          child: MaterialApp.router(
            theme: AppTheme.light(),
            locale: appLocale,
            supportedLocales: const [appLocale],
            localizationsDelegates: appLocalizationsDelegates,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Blokade'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, 'Nova blokada'));
      await tester.pumpAndSettle();
      await selectInDialog(tester, 0, 'SC Neretva');
      await selectInDialog(tester, 1, 'Teren A');
      await acceptDatePicker(tester, 0);
      await acceptTimePicker(tester, 0);
      await acceptTimePicker(tester, 1);
      await selectInDialog(tester, 2, 'Održavanje');
      await tester.tap(find.text('Sačuvaj'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Otvori rezervacije'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Ruta: /reservations?facilityId=1&courtId=5&date=${dateJson(today())}&from=%2Fschedule',
        ),
        findsOneWidget,
      );
    });

    testWidgets('bez ijednog objekta forma blokade se ne otvara', (
      tester,
    ) async {
      backend.responses['GET /facilities'] = (_) =>
          jsonResponse(pageJson(const []), 200);
      await openBlocks(tester);

      await tester.tap(find.widgetWithText(FilledButton, 'Nova blokada'));
      await tester.pumpAndSettle();

      expect(find.byType(Dialog), findsNothing);
      expect(
        find.text(
          'Nema sportskih objekata. Prvo dodajte objekat i teren, pa blokadu.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('objekat bez terena ima objašnjenje ispod polja "Teren"', (
      tester,
    ) async {
      const reason = 'Objekat nema terena. Prvo mu dodajte teren.';
      final courtsOf1 = backend.responses['GET /courts']!;
      backend.responses['GET /courts'] = (request) =>
          request.url.queryParameters['sportsFacilityId'] == '1'
          ? courtsOf1(request)
          : jsonResponse(pageJson(const []), 200);
      await openBlocks(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Nova blokada'));
      await tester.pumpAndSettle();
      expect(find.text(reason), findsNothing);

      await selectInDialog(tester, 0, 'Arena');
      expect(find.text(reason), findsOneWidget);
      await selectInDialog(tester, 0, 'SC Neretva');
      expect(find.text(reason), findsNothing);
    });

    testWidgets('bez aktivnih razloga blokade forma se ne otvara', (
      tester,
    ) async {
      backend.responses['GET /block-reasons'] = (_) =>
          jsonResponse(pageJson(const []), 200);
      await openBlocks(tester);

      await tester.tap(find.widgetWithText(FilledButton, 'Nova blokada'));
      await tester.pumpAndSettle();

      expect(find.text('Nema aktivnih razloga blokade'), findsOneWidget);
      await tester.tap(find.text('Odustani'));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
    });
  });
}
