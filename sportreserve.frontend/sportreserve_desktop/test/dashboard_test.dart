import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';
import 'package:sportreserve_desktop/app.dart';
import 'package:sportreserve_desktop/features/dashboard/presentation/dashboard_page.dart';
import 'package:sportreserve_desktop/features/schedule/data/local_time.dart';
import 'package:sportreserve_desktop/router.dart';
import 'package:sportreserve_desktop/widgets/picker_fields.dart';

import 'package:sportreserve_desktop/shell/navigation_items.dart';

import 'support/auth_overrides.dart';
import 'support/dashboard_fixtures.dart';
import 'support/facility_fixtures.dart';
import 'support/fake_backend.dart';
import 'support/reservation_fixtures.dart';

const String _path = '/admin/dashboard';

const Map<String, Object?> _periodErrorJson = {
  'message': 'Podaci nisu ispravni.',
  'errors': {
    'dateTo': ['Period može imati najviše 366 dana.'],
  },
};

void main() {
  setUpAll(initializeAppFormatting);

  late FakeBackend backend;

  setUp(() {
    backend = FakeBackend();
    backend.responses['GET $_path'] = (_) => jsonResponse(dashboardJson(), 200);
  });

  Future<void> openPage(WidgetTester tester) =>
      pumpDesktopPage(tester, backend, const DashboardPage());

  Map<String, String> lastQuery() =>
      backend.sent('GET', _path).last.url.queryParameters;

  ButtonStyleButton applyButton(WidgetTester tester) =>
      tester.widget(find.widgetWithText(FilledButton, 'Primijeni'));

  /// Bira [day] u kalendaru polja s rednim brojem [index] (0 = od, 1 = do).
  Future<void> pickDay(WidgetTester tester, int index, int day) async {
    await tester.tap(find.byIcon(Icons.calendar_today_outlined).at(index));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(Dialog), matching: find.text('$day')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(Dialog), matching: find.text('Uredu')),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('zadano traži tekući mjesec i prikazuje sve pokazatelje', (
    tester,
  ) async {
    await openPage(tester);

    final now = today();
    expect(lastQuery(), {
      'dateFrom': dateJson(DateTime(now.year, now.month)),
      'dateTo': dateJson(DateTime(now.year, now.month + 1, 0)),
    });
    for (final text in [
      '14',
      'Aktivni: 13',
      '38',
      'Aktivni: 35',
      '512',
      '+27 u periodu',
      'Otkazano: 16,7%',
      'Mali fudbal',
      '66,7%',
      '33,3%',
      '01.12.',
      'R-2026-01482',
      'SC Neretva · Teren A',
      'Amra Hodžić',
      'Potvrđena',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    final chart = tester.widget<BarChart>(find.byType(BarChart));
    expect(chart.data.barGroups.map((group) => group.barRods.single.toY), [
      4,
      0,
      2,
    ]);
  });

  testWidgets('novi period se šalje tek na "Primijeni"', (tester) async {
    await openPage(tester);

    await pickDay(tester, 0, 5);
    expect(backend.sent('GET', _path), hasLength(1));

    await tester.tap(find.text('Primijeni'));
    await tester.pumpAndSettle();

    final now = today();
    expect(backend.sent('GET', _path), hasLength(2));
    expect(lastQuery()['dateFrom'], dateJson(DateTime(now.year, now.month, 5)));
  });

  testWidgets('"do" prije "od" se ne može poslati', (tester) async {
    await openPage(tester);

    await pickDay(tester, 0, 20);
    await pickDay(tester, 1, 10);

    expect(
      find.text('Datum "do" ne može biti prije datuma "od".'),
      findsOneWidget,
    );
    expect(applyButton(tester).onPressed, isNull);
    expect(backend.sent('GET', _path), hasLength(1));
  });

  testWidgets('greška backenda za period je ispod polja dok se datum ne '
      'promijeni', (tester) async {
    await openPage(tester);
    backend.responses['GET $_path'] = (_) =>
        jsonResponse(_periodErrorJson, 400);

    await tester.tap(find.text('Primijeni'));
    await tester.pumpAndSettle();

    expect(find.text('Period može imati najviše 366 dana.'), findsOneWidget);
    expect(find.text('512'), findsOneWidget);
    expect(applyButton(tester).onPressed, isNull);

    await pickDay(tester, 1, 10);

    expect(find.text('Period može imati najviše 366 dana.'), findsNothing);
    expect(applyButton(tester).onPressed, isNotNull);
  });

  testWidgets('greška servera nudi ponovni pokušaj', (tester) async {
    backend.responses['GET $_path'] = (_) =>
        jsonResponse({'message': 'Greška na serveru.'}, 500);
    await openPage(tester);
    expect(find.text('Greška na serveru.'), findsOneWidget);

    backend.responses['GET $_path'] = (_) => jsonResponse(dashboardJson(), 200);
    await tester.tap(find.text('Pokušaj ponovo'));
    await tester.pumpAndSettle();

    expect(find.text('Greška na serveru.'), findsNothing);
    expect(find.text('512'), findsOneWidget);
  });

  testWidgets('greška perioda poslije neuspjelog prvog učitavanja ne ostavlja '
      'učitavanje na ekranu', (tester) async {
    backend.responses['GET $_path'] = (_) =>
        jsonResponse({'message': 'Greška na serveru.'}, 500);
    await openPage(tester);
    backend.responses['GET $_path'] = (_) =>
        jsonResponse(_periodErrorJson, 400);

    await tester.tap(find.text('Primijeni'));
    await tester.pumpAndSettle();

    expect(find.text('Period može imati najviše 366 dana.'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Greška na serveru.'), findsNothing);
  });

  testWidgets('"Pokušaj ponovo" ne šalje neispravan period', (tester) async {
    backend.responses['GET $_path'] = (_) =>
        jsonResponse({'message': 'Greška na serveru.'}, 500);
    await openPage(tester);
    await pickDay(tester, 0, 20);
    await pickDay(tester, 1, 10);

    await tester.tap(find.text('Pokušaj ponovo'));
    await tester.pumpAndSettle();

    expect(backend.sent('GET', _path), hasLength(1));
  });

  testWidgets('zakašnjela greška starog perioda ne važi za novi datum', (
    tester,
  ) async {
    await openPage(tester);
    final response = Completer<http.Response>();
    backend.responses['GET $_path'] = (_) => response.future;
    await tester.tap(find.text('Primijeni'));
    // Traka učitavanja se stalno animira, pa pumpAndSettle čeka tek poslije odgovora.
    await tester.pump();
    final field = tester.widget<DatePickerField>(
      find.byType(DatePickerField).last,
    );
    field.onChanged(field.value!.subtract(const Duration(days: 3)));

    response.complete(jsonResponse(_periodErrorJson, 400));
    await tester.pumpAndSettle();

    expect(find.text('Period može imati najviše 366 dana.'), findsNothing);
    expect(applyButton(tester).onPressed, isNotNull);
  });

  testWidgets('period bez rezervacija ima poruku umjesto grafikona', (
    tester,
  ) async {
    backend.responses['GET $_path'] = (_) => jsonResponse(
      dashboardJson(reservationCount: 0, recentReservations: []),
      200,
    );
    await openPage(tester);

    expect(find.byType(BarChart), findsNothing);
    expect(
      find.text('Nema rezervacija u odabranom periodu.'),
      findsNWidgets(2),
    );
    expect(find.text('Otkazano: 0,0%'), findsOneWidget);
    expect(find.text('Još nema potvrđenih rezervacija.'), findsOneWidget);
  });

  /// Odgovor za period koji je ekran tražio, kao pravi backend.
  void respondWithRequestedPeriod() =>
      backend.responses['GET $_path'] = (request) => jsonResponse({
        ...dashboardJson(),
        'dateFrom': request.url.queryParameters['dateFrom'],
        'dateTo': request.url.queryParameters['dateTo'],
      }, 200);

  testWidgets(
    'dok novi datumi nisu primijenjeni piše koji je period prikazan',
    (tester) async {
      respondWithRequestedPeriod();
      await openPage(tester);
      expect(find.textContaining('Prikazan je period'), findsNothing);

      await pickDay(tester, 0, 5);

      final now = today();
      final from = DateFormatter.date(DateTime(now.year, now.month));
      final to = DateFormatter.date(DateTime(now.year, now.month + 1, 0));
      expect(find.text('Prikazan je period $from – $to'), findsOneWidget);

      await tester.tap(find.text('Primijeni'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Prikazan je period'), findsNothing);
    },
  );

  group('prelaz na modul', () {
    final start = DateTime.utc(2026, 11, 28, 18);

    Future<GoRouter> openApp(WidgetTester tester) async {
      backend.responses['GET /users/me'] = (_) => jsonResponse(adminJson, 200);
      stubLookups(backend);
      backend.responses['GET /facilities'] = (_) =>
          jsonResponse(pageJson([facilityJson(1, 'SC Neretva')]), 200);
      backend.responses['GET /reservation-statuses'] = (_) =>
          jsonResponse(pageJson(statusesJson()), 200);
      backend.responses['GET /cancellation-reasons'] = (_) =>
          jsonResponse(pageJson([referenceJson(31, 'Kvar na terenu')]), 200);
      backend.responses['GET /admin/reservations'] = (_) =>
          jsonResponse(pageJson([reservationJson(7, start: start)]), 200);
      backend.responses['GET /admin/reservations/7'] = (_) =>
          jsonResponse(reservationDetailsJson(7, start: start), 200);
      tester.view.physicalSize = const Size(2700, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: authOverrides(
            storage: MemorySessionStorage(validToken()),
            handler: backend.handle,
          ),
          child: const DesktopApp(),
        ),
      );
      await tester.pumpAndSettle();
      return ProviderScope.containerOf(tester.element(find.byType(DesktopApp)))
          .read(routerProvider);
    }

    testWidgets('kartica otvara svoj modul', (tester) async {
      final router = await openApp(tester);

      await tester.tap(find.text('Aktivni: 13'));
      await tester.pumpAndSettle();

      expect(router.state.uri.path, '/facilities');
    });

    testWidgets('"Nazad" vraća na dashboard, a iz menija ga nema', (
      tester,
    ) async {
      final router = await openApp(tester);
      final back = find.widgetWithText(TextButton, 'Nazad na Dashboard');
      expect(back, findsNothing);

      await tester.tap(find.text('Aktivni: 13'));
      await tester.pumpAndSettle();
      await tester.tap(back);
      await tester.pumpAndSettle();
      expect(router.state.uri.toString(), '/dashboard');
      expect(back, findsNothing);

      await tester.tap(find.text('Sportski objekti').first);
      await tester.pumpAndSettle();
      expect(router.state.uri.toString(), '/facilities');
      expect(back, findsNothing);
    });

    testWidgets('nepoznat ekran u linku ne daje "Nazad"', (tester) async {
      final router = await openApp(tester);

      for (final from in ['/nepoznato', 'https://example.com', '/facilities']) {
        router.go(pathWithBack('/facilities', from: from));
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.arrow_back), findsNothing, reason: from);
      }
    });

    testWidgets('kartica rezervacija prenosi prikazani period', (tester) async {
      await openApp(tester);

      await tester.tap(find.text('Otkazano: 16,7%'));
      await tester.pumpAndSettle();

      final list = backend.sent('GET', '/admin/reservations').single;
      expect(list.url.queryParameters['dateFrom'], '2026-12-01');
      expect(list.url.queryParameters['dateTo'], '2026-12-03');
    });

    testWidgets(
      'primijenjeni period ostaje poslije povratka, a odjava ga briše',
      (tester) async {
        respondWithRequestedPeriod();
        backend.responses['POST /auth/logout'] = (_) => http.Response('', 204);
        backend.responses['POST /auth/login'] = (_) => jsonResponse({
          'token': 'novi',
          'expiresUtc': DateTime.now()
              .toUtc()
              .add(const Duration(hours: 1))
              .toIso8601String(),
          'user': adminJson,
        }, 200);
        await openApp(tester);
        final defaultQuery = lastQuery();
        await pickDay(tester, 0, 5);
        await pickDay(tester, 1, 10);
        await tester.tap(find.text('Primijeni'));
        await tester.pumpAndSettle();
        final applied = lastQuery();
        expect(applied, isNot(defaultQuery));

        await tester.tap(find.text('Otkazano: 16,7%'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Dashboard'));
        await tester.pumpAndSettle();

        expect(backend.sent('GET', _path), hasLength(3));
        expect(lastQuery(), applied);

        await tester.tap(find.text('Odjava'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextFormField).first, 'desktop');
        await tester.enterText(find.byType(TextFormField).last, 'test');
        await tester.tap(find.widgetWithText(FilledButton, 'Prijava'));
        await tester.pumpAndSettle();

        expect(backend.sent('GET', _path), hasLength(4));
        expect(lastQuery(), defaultQuery);
      },
    );

    testWidgets('red otvara rezervaciju i njen dan', (tester) async {
      final router = await openApp(tester);

      await tester.tap(find.text('R-2026-01482'));
      await tester.pumpAndSettle();

      final day = dateJson(start.toLocal());
      expect(
        router.state.uri.toString(),
        '/reservations?date=$day&id=7&from=%2Fdashboard',
      );
      expect(backend.sent('GET', '/admin/reservations/7'), hasLength(1));
      final list = backend.sent('GET', '/admin/reservations').single;
      expect(list.url.queryParameters['dateFrom'], day);
      expect(list.url.queryParameters['dateTo'], day);
    });
  });
}
