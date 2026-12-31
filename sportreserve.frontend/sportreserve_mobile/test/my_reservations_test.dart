import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';
import 'package:sportreserve_mobile/app.dart';
import 'package:sportreserve_mobile/features/reservations/presentation/my_reservation_card.dart';

import 'support/auth_overrides.dart';
import 'support/fake_backend.dart';
import 'support/reservation_fixtures.dart';

const _listPath = '/reservations';
const _detailsPath = '/reservations/7';
const _cancelPath = '/reservations/7/cancel';

final _cancelButton = find.widgetWithText(OutlinedButton, 'Otkaži rezervaciju');
final _dialogButton = find.widgetWithText(FilledButton, 'Otkaži rezervaciju');
const _cancelledMessage =
    'Rezervacija R-2026-01482 je otkazana. '
    'Potvrdu šaljemo na mobile@example.com.';

Future<void> _pumpHome(WidgetTester tester, FakeBackend backend) async {
  tester.view.physicalSize = const Size(1080, 2800);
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

Future<void> _openTab(WidgetTester tester, String title) async {
  await tester.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(title)),
  );
  await tester.pumpAndSettle();
}

Future<void> _openList(WidgetTester tester, FakeBackend backend) async {
  await _pumpHome(tester, backend);
  await _openTab(tester, 'Rezervacije');
}

Future<void> _openDetails(WidgetTester tester, FakeBackend backend) async {
  await _openList(tester, backend);
  await tester.tap(find.byType(MyReservationCard).first);
  await tester.pumpAndSettle();
}

Future<void> _openDialog(WidgetTester tester) async {
  await tester.tap(_cancelButton);
  await tester.pumpAndSettle();
}

Future<void> _tapStatusTab(WidgetTester tester, String label) async {
  await tester.tap(find.widgetWithText(Tab, label));
  await tester.pumpAndSettle();
}

/// Bira [option] u padajućoj listi koja trenutno prikazuje [current].
Future<void> _select(WidgetTester tester, String current, String option) async {
  await tester.tap(find.text(current).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

/// Rezerviše termin u 19:00 od početnog ekrana do poruke uspjeha.
Future<void> _book(WidgetTester tester) async {
  await tester.tap(find.text('SC Neretva'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Pogledaj slobodne termine'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('19:00'));
  await tester.pump();
  await tester.tap(find.widgetWithText(FilledButton, 'Nastavi'));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(FilledButton, 'Potvrdi rezervaciju'));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(FilledButton, 'Potvrdi'));
  await tester.pumpAndSettle();
}

List<Map<String, String>> _queries(FakeBackend backend) => [
  for (final request in backend.sent('GET', _listPath))
    request.url.queryParameters,
];

List<int> _shownIds(WidgetTester tester) => [
  for (final card in tester.widgetList<MyReservationCard>(
    find.byType(MyReservationCard),
  ))
    card.reservation.id,
];

FakeBackend _listBackend(List<Map<String, Object?>> items) =>
    myReservationsBackend()
      ..responses['GET $_listPath'] = (_) => jsonResponse(pageJson(items), 200);

DateTime _day(int offset, {int hour = 10}) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day + offset, hour);
}

http.Response _error(int status, String message) =>
    jsonResponse({'message': message}, status);

void main() {
  setUpAll(initializeAppFormatting);

  group('lista', () {
    testWidgets('prvi zahtjev nema filtera, a stavka prikazuje termin', (
      tester,
    ) async {
      final backend = myReservationsBackend();
      await _openList(tester, backend);

      expect(_queries(backend), [
        {'page': '1', 'pageSize': '10', 'tab': 'All'},
      ]);
      final start = tomorrowAt(19);
      final card = find.byType(MyReservationCard);
      for (final text in [
        '${start.day}',
        DateFormatter.monthShort(start).toUpperCase(),
        'SC Neretva',
        'Teren A · Mali fudbal',
        '${DateFormatter.weekdayShort(start)} · 19:00–20:00',
        'Potvrđena',
      ]) {
        expect(
          find.descendant(of: card, matching: find.text(text)),
          findsOneWidget,
          reason: text,
        );
      }
    });

    testWidgets('godina stoji samo uz termin koji nije ove godine', (
      tester,
    ) async {
      final now = DateTime.now();
      await _openList(
        tester,
        _listBackend([
          reservationItemJson(
            1,
            status: 'Completed',
            start: DateTime(now.year - 1, 5, 9, 20),
          ),
          reservationItemJson(
            2,
            status: 'Completed',
            start: DateTime(now.year, 1, 1, 8),
          ),
        ]),
      );

      expect(find.text('${now.year - 1}'), findsOneWidget);
      expect(find.text('${now.year}'), findsNothing);
    });

    testWidgets('kartica, mjesec i sport stižu serveru zajedno', (
      tester,
    ) async {
      final backend = myReservationsBackend();
      await _openList(tester, backend);
      final now = DateTime.now();

      await _tapStatusTab(tester, 'Završene');
      await _select(
        tester,
        'Svi mjeseci',
        DateFormatter.monthYear(DateTime(now.year, now.month)),
      );
      await _select(tester, 'Svi sportovi', 'Tenis');
      expect(_queries(backend).last, {
        'page': '1',
        'pageSize': '10',
        'tab': 'Completed',
        'year': '${now.year}',
        'month': '${now.month}',
        'sportId': '22',
      });

      await _select(
        tester,
        DateFormatter.monthYear(DateTime(now.year, now.month)),
        'Svi mjeseci',
      );
      expect(_queries(backend).last, {
        'page': '1',
        'pageSize': '10',
        'tab': 'Completed',
        'sportId': '22',
      });

      final sent = _queries(backend).length;
      await _tapStatusTab(tester, 'Završene');
      expect(_queries(backend), hasLength(sent));
    });

    testWidgets('sekcije dijele samo karticu "Sve"', (tester) async {
      final backend = _listBackend([
        reservationItemJson(1, start: _day(1)),
        reservationItemJson(2, start: _day(3)),
        reservationItemJson(3, status: 'Cancelled', start: _day(5)),
        reservationItemJson(4, status: 'Completed', start: _day(-2)),
      ]);
      await _openList(tester, backend);

      expect(_shownIds(tester), [1, 2, 3, 4]);
      final upcoming = tester.getTopLeft(find.text('PREDSTOJEĆE')).dy;
      final earlier = tester.getTopLeft(find.text('RANIJE')).dy;
      double top(int index) =>
          tester.getTopLeft(find.byType(MyReservationCard).at(index)).dy;
      expect(upcoming, lessThan(top(0)));
      expect(earlier, inExclusiveRange(top(1), top(2)));

      await _tapStatusTab(tester, 'Otkazane');
      expect(find.text('PREDSTOJEĆE'), findsNothing);
      expect(find.text('RANIJE'), findsNothing);
    });

    testWidgets('termin koji je počeo ne povlači budući među ranije', (
      tester,
    ) async {
      // Tako izgleda lista učitana prije početka prvog termina.
      final started = DateTime.now().subtract(const Duration(minutes: 5));
      await _openList(
        tester,
        _listBackend([
          reservationItemJson(1, start: started),
          reservationItemJson(2, start: _day(3)),
          reservationItemJson(3, status: 'Completed', start: _day(-2)),
        ]),
      );

      expect(_shownIds(tester), [2, 1, 3]);
      expect(
        tester
            .widgetList<MyReservationCard>(find.byType(MyReservationCard))
            .map((card) => card.upcoming),
        [true, false, false],
      );
    });

    testWidgets('prazna sekcija nema naslov', (tester) async {
      await _openList(
        tester,
        _listBackend([
          reservationItemJson(4, status: 'Completed', start: _day(-2)),
        ]),
      );

      expect(find.text('PREDSTOJEĆE'), findsNothing);
      expect(find.text('RANIJE'), findsOneWidget);
    });

    testWidgets('skrolanje učita sljedeću stranicu jednom', (tester) async {
      final backend = myReservationsBackend();
      backend.responses['GET $_listPath'] = (request) {
        final page = int.parse(request.url.queryParameters['page']!);
        return jsonResponse({
          'items': [
            for (var i = (page - 1) * 10 + 1; i <= 13 && i <= page * 10; i++)
              reservationItemJson(i, status: 'Completed', start: _day(-i)),
          ],
          'totalCount': 13,
          'page': page,
          'pageSize': 10,
        }, 200);
      };
      await _openList(tester, backend);
      for (var i = 0; i < 2; i++) {
        await tester.drag(
          find.byType(CustomScrollView).last,
          const Offset(0, -4000),
        );
        await tester.pumpAndSettle();
      }

      expect(_shownIds(tester).last, 13);
      expect(_queries(backend).map((query) => query['page']), ['1', '2']);
    });

    testWidgets('zakašnjeli odgovor stare kartice ne prepiše novu', (
      tester,
    ) async {
      final backend = myReservationsBackend();
      await _openList(tester, backend);
      final slow = Completer<http.Response>();
      backend.responses['GET $_listPath'] = (request) =>
          request.url.queryParameters['tab'] == 'Completed'
          ? slow.future
          : jsonResponse(
              pageJson([reservationItemJson(4, status: 'Cancelled')]),
              200,
            );

      await tester.tap(find.widgetWithText(Tab, 'Završene'));
      await tester.pump();
      await tester.tap(find.widgetWithText(Tab, 'Otkazane'));
      await tester.pumpAndSettle();
      slow.complete(jsonResponse(pageJson([reservationItemJson(3)]), 200));
      await tester.pumpAndSettle();

      expect(_shownIds(tester), [4]);
    });

    testWidgets('prazna lista razlikuje filter od korisnika bez rezervacija', (
      tester,
    ) async {
      await _openList(tester, _listBackend([]));
      expect(find.textContaining('Još nemate rezervacija.'), findsOneWidget);

      await _tapStatusTab(tester, 'Otkazane');
      expect(
        find.text('Nema rezervacija za izabrane filtere.'),
        findsOneWidget,
      );
    });

    for (final path in [_listPath, '/sports']) {
      testWidgets('greška $path se može ponoviti', (tester) async {
        final backend = myReservationsBackend();
        await _pumpHome(tester, backend);
        final respond = backend.responses['GET $path']!;
        backend.responses['GET $path'] = (_) =>
            _error(500, 'Greška na serveru.');
        await _openTab(tester, 'Rezervacije');
        expect(find.text('Greška na serveru.'), findsOneWidget);

        backend.responses['GET $path'] = respond;
        await tester.tap(find.text('Pokušaj ponovo'));
        await tester.pumpAndSettle();
        expect(_shownIds(tester), [7]);
      });
    }

    testWidgets('povlačenje učita promjene s drugog uređaja', (tester) async {
      final backend = myReservationsBackend();
      await _openList(tester, backend);
      backend.responses['GET $_listPath'] = (_) => jsonResponse(
        pageJson([reservationItemJson(7, status: 'Cancelled')]),
        200,
      );

      await tester.fling(
        find.byType(MyReservationCard),
        const Offset(0, 600),
        1000,
      );
      await tester.pumpAndSettle();
      expect(find.widgetWithText(StatusChip, 'Otkazana'), findsOneWidget);
    });

    testWidgets('istekla sesija vodi na prijavu', (tester) async {
      final backend = myReservationsBackend()
        ..responses['GET $_listPath'] = (_) => http.Response('', 401);
      await _openList(tester, backend);
      expect(find.text('Zaboravljena lozinka?'), findsOneWidget);
    });
  });

  group('nova rezervacija', () {
    // Nova je po terminu druga, pa bez isticanja ne bi bila na vrhu.
    FakeBackend backendWithEarlier() => _listBackend([
      reservationItemJson(5, start: tomorrowAt(8)),
      reservationItemJson(7),
      reservationItemJson(4, status: 'Completed', start: _day(-2)),
    ]);

    testWidgets('na vrhu je i kad tab ranije nije otvoren', (tester) async {
      final backend = backendWithEarlier();
      await _pumpHome(tester, backend);
      await _book(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Moje rezervacije'));
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(_shownIds(tester), [7, 5, 4]);
      expect(_queries(backend), hasLength(1));
    });

    testWidgets('u otvorenom tabu vraća filtere na početne', (tester) async {
      final backend = backendWithEarlier();
      await _openList(tester, backend);
      expect(_shownIds(tester), [5, 7, 4]);
      await _tapStatusTab(tester, 'Otkazane');
      await _select(tester, 'Svi sportovi', 'Tenis');

      await _openTab(tester, 'Objekti');
      await _book(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Moje rezervacije'));
      await tester.pumpAndSettle();

      expect(_shownIds(tester), [7, 5, 4]);
      expect(_queries(backend).last, {
        'page': '1',
        'pageSize': '10',
        'tab': 'All',
      });
      expect(find.text('Svi sportovi'), findsOneWidget);
      expect(tester.widget<TabBar>(find.byType(TabBar)).controller!.index, 0);

      // Promjena filtera vraća redoslijed s backenda.
      await _select(tester, 'Svi sportovi', 'Tenis');
      expect(_shownIds(tester), [5, 7, 4]);
    });

    testWidgets('poslije ponovne prijave se više ne ističe', (tester) async {
      final backend = backendWithEarlier()
        ..responses['POST /auth/logout'] = ((_) => http.Response('', 204))
        ..responses['POST /auth/login'] = (_) => jsonResponse({
          'token': 'novi',
          'expiresUtc': DateTime.now()
              .toUtc()
              .add(const Duration(hours: 1))
              .toIso8601String(),
          'user': userJson,
        }, 200);
      await _pumpHome(tester, backend);
      await _book(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Moje rezervacije'));
      await tester.pumpAndSettle();
      expect(_shownIds(tester), [7, 5, 4]);

      await _openTab(tester, 'Profil');
      await tester.tap(find.text('Odjava'));
      await tester.pumpAndSettle();
      expect(_queries(backend), hasLength(1));

      await tester.enterText(find.byType(TextFormField).first, 'mobile');
      await tester.enterText(find.byType(TextFormField).last, 'test');
      await tester.tap(find.byType(SubmitButton));
      await tester.pumpAndSettle();
      await _openTab(tester, 'Rezervacije');
      expect(_shownIds(tester), [5, 7, 4]);
    });

    testWidgets('neizvjestan ishod potvrde osvježi listu', (tester) async {
      final backend = myReservationsBackend();
      await _openList(tester, backend);
      await _openTab(tester, 'Objekti');
      backend.responses['POST /reservations/7/confirm'] = (_) =>
          throw http.ClientException('prekid');
      backend.responses['GET $_detailsPath'] = (_) =>
          throw http.ClientException('prekid');

      await _book(tester);
      expect(_queries(backend), hasLength(2));
    });
  });

  group('detalji', () {
    testWidgets('prikazuju podatke i historiju bez imena administratora', (
      tester,
    ) async {
      final backend = myReservationsBackend()
        ..responses['GET $_detailsPath'] = (_) => jsonResponse(
          reservationJson(
            status: 'Cancelled',
            note: 'Trebaju nam lopte',
            history: [
              historyJson('Pending', changedByName: 'Amra Hodžić'),
              historyJson(
                'Cancelled',
                actor: 'Admin',
                changedByName: 'Selma Kovač',
                reason: 'Kvar na terenu',
              ),
            ],
          ),
          200,
        );
      await _openDetails(tester, backend);

      final start = tomorrowAt(19);
      for (final text in [
        'R-2026-01482',
        'SC Neretva',
        'Bulevar 12, Mostar',
        'Teren A · Mali fudbal',
        '${DateFormatter.weekday(start)}, ${DateFormatter.date(start)}',
        '19:00–20:00',
        '60,00 KM',
        'Trebaju nam lopte',
        'HISTORIJA STATUSA',
        'Na čekanju',
        '14.10.2026. 09:12 · Korisnik',
        '14.10.2026. 09:12 · Administrator',
        'Razlog: Kvar na terenu',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.textContaining('Selma'), findsNothing);
    });

    testWidgets('Back bez promjene čuva filter i ne učitava listu', (
      tester,
    ) async {
      final backend = myReservationsBackend();
      await _openList(tester, backend);
      await _tapStatusTab(tester, 'Predstojeće');
      await tester.tap(find.byType(MyReservationCard));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(_shownIds(tester), [7]);
      expect(_queries(backend).map((query) => query['tab']), [
        'All',
        'Upcoming',
      ]);
    });

    testWidgets('nepostojeća rezervacija prikazuje poruku backenda', (
      tester,
    ) async {
      final backend = myReservationsBackend()
        ..responses['GET $_detailsPath'] = (_) =>
            _error(404, 'Rezervacija ne postoji.');
      await _openDetails(tester, backend);
      expect(find.text('Rezervacija ne postoji.'), findsOneWidget);
    });

    testWidgets('prije roka se može otkazati', (tester) async {
      await _openDetails(tester, myReservationsBackend());
      expect(
        find.text(
          'Otkazivanje je moguće do '
          '${DateFormatter.date(tomorrowAt(17))} u 17:00.',
        ),
        findsOneWidget,
      );
      expect(tester.widget<OutlinedButton>(_cancelButton).enabled, isTrue);
    });

    for (final (title, deadline, expected) in [
      (
        'danas',
        // Ponoć je uvijek prošla, a uvijek je današnja.
        _day(0, hour: 0),
        'Rok za otkazivanje je istekao u 00:00.',
      ),
      (
        'ranije',
        DateTime(2026, 10, 15, 17),
        'Rok za otkazivanje je istekao 15.10.2026. u 17:00.',
      ),
    ]) {
      testWidgets('rok istekao $title: dugme onemogućeno uz razlog', (
        tester,
      ) async {
        final backend = myReservationsBackend()
          ..responses['GET $_detailsPath'] = (_) => jsonResponse(
            reservationJson(status: 'Confirmed', deadline: deadline),
            200,
          );
        await _openDetails(tester, backend);
        expect(find.text(expected), findsOneWidget);
        expect(tester.widget<OutlinedButton>(_cancelButton).enabled, isFalse);
      });
    }

    for (final status in ['Cancelled', 'Completed']) {
      testWidgets('$status nema dugme za otkazivanje', (tester) async {
        final backend = myReservationsBackend()
          ..responses['GET $_detailsPath'] = (_) =>
              jsonResponse(reservationJson(status: status), 200);
        await _openDetails(tester, backend);
        expect(_cancelButton, findsNothing);
        expect(find.textContaining('tkazivanje je'), findsNothing);
      });
    }
  });

  group('otkazivanje', () {
    testWidgets('"Odustani" ne šalje ništa', (tester) async {
      final backend = myReservationsBackend();
      await _openDetails(tester, backend);
      await _openDialog(tester);
      await tester.tap(find.text('Odustani'));
      await tester.pumpAndSettle();
      expect(backend.sent('POST', _cancelPath), isEmpty);
    });

    for (final (title, reason, reasonId) in [
      ('s razlogom', 'Promjena plana', 32),
      ('bez razloga', null, null),
    ]) {
      testWidgets('$title mijenja detalj i listu', (tester) async {
        final backend = myReservationsBackend();
        await _openDetails(tester, backend);
        await _openDialog(tester);
        if (reason != null) await _select(tester, 'Bez razloga', reason);
        await tester.tap(_dialogButton);
        await tester.pumpAndSettle();

        expect(jsonDecode(backend.sent('POST', _cancelPath).single.body), {
          'cancellationReasonId': reasonId,
        });
        expect(find.text(_cancelledMessage), findsOneWidget);
        expect(find.widgetWithText(StatusChip, 'Otkazana'), findsOneWidget);
        expect(_cancelButton, findsNothing);

        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(find.widgetWithText(StatusChip, 'Otkazana'), findsOneWidget);
        expect(_queries(backend), hasLength(2));
      });
    }

    testWidgets('radi i kad se razlozi ne učitaju', (tester) async {
      final backend = myReservationsBackend()
        ..responses['GET /cancellation-reasons'] = (_) =>
            _error(500, 'Greška na serveru.');
      await _openDetails(tester, backend);
      await _openDialog(tester);
      expect(find.text('Bez razloga'), findsNothing);

      await tester.tap(_dialogButton);
      await tester.pumpAndSettle();
      expect(find.text(_cancelledMessage), findsOneWidget);
    });

    testWidgets('odbijanje backenda: poruka i svjež detalj', (tester) async {
      const message =
          'Rezervaciju je moguće otkazati najkasnije 2 sata prije početka '
          'termina.';
      final backend = myReservationsBackend()
        ..responses['POST $_cancelPath'] = (_) => _error(400, message);
      await _openDetails(tester, backend);
      await _openDialog(tester);
      await tester.tap(_dialogButton);
      await tester.pumpAndSettle();

      expect(find.text(message), findsOneWidget);
      expect(find.text(_cancelledMessage), findsNothing);
      expect(backend.sent('GET', _detailsPath), hasLength(2));
      expect(_queries(backend), hasLength(2));
    });

    testWidgets('nepoznat ishod: lista se ipak ponovo učita', (tester) async {
      final backend = myReservationsBackend();
      final respond = backend.responses['POST $_cancelPath']!;
      backend.responses['POST $_cancelPath'] = (request) async {
        await respond(request);
        // Otkazivanje je prošlo, ali ni odgovor ni novo čitanje detalja ne stignu.
        backend.responses['GET $_detailsPath'] = (_) =>
            throw http.ClientException('prekid');
        throw http.ClientException('prekid');
      };
      await _openDetails(tester, backend);
      await _openDialog(tester);
      await tester.tap(_dialogButton);
      await tester.pumpAndSettle();
      expect(find.text(_cancelledMessage), findsNothing);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(StatusChip, 'Otkazana'), findsOneWidget);
    });

    testWidgets('uspjeh briše grešku ranijeg osvježavanja', (tester) async {
      const message = 'Greška na serveru.';
      final backend = myReservationsBackend();
      await _openDetails(tester, backend);
      final respond = backend.responses['GET $_detailsPath']!;
      backend.responses['GET $_detailsPath'] = (_) => _error(500, message);
      await tester.fling(find.byType(ListView), const Offset(0, 600), 1000);
      await tester.pumpAndSettle();
      expect(find.text(message), findsOneWidget);

      backend.responses['GET $_detailsPath'] = respond;
      await _openDialog(tester);
      await tester.tap(_dialogButton);
      await tester.pumpAndSettle();
      expect(find.text(_cancelledMessage), findsOneWidget);
      expect(find.text(message), findsNothing);
    });

    testWidgets('neaktivan razlog: poruka o razlogu', (tester) async {
      const message =
          'Izabrani razlog otkazivanja ne postoji ili nije aktivan.';
      final backend = myReservationsBackend()
        ..responses['POST $_cancelPath'] = (_) => jsonResponse({
          'message': 'Podaci nisu ispravni.',
          'errors': {
            'cancellationReasonId': [message],
          },
        }, 400);
      await _openDetails(tester, backend);
      await _openDialog(tester);
      await tester.tap(_dialogButton);
      await tester.pumpAndSettle();
      expect(find.text(message), findsOneWidget);
    });

    testWidgets('izgubljen odgovor: otkazana rezervacija je uspjeh', (
      tester,
    ) async {
      final backend = myReservationsBackend();
      final respond = backend.responses['POST $_cancelPath']!;
      backend.responses['POST $_cancelPath'] = (request) async {
        await respond(request);
        throw http.ClientException('prekid');
      };
      await _openDetails(tester, backend);
      await _openDialog(tester);
      await tester.tap(_dialogButton);
      await tester.pumpAndSettle();

      expect(find.text(_cancelledMessage), findsOneWidget);
      expect(find.widgetWithText(StatusChip, 'Otkazana'), findsOneWidget);
    });

    testWidgets('izlaz dok zahtjev traje ipak osvježi listu', (tester) async {
      final backend = myReservationsBackend();
      final respond = backend.responses['POST $_cancelPath']!;
      final arrived = Completer<void>();
      backend.responses['POST $_cancelPath'] = (request) async {
        await arrived.future;
        return respond(request);
      };
      await _openDetails(tester, backend);
      await _openDialog(tester);
      await tester.tap(_dialogButton);
      // Indikator u dugmetu se vrti, pa pumpAndSettle ovdje ne bi završio.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.byType(BackButton));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      arrived.complete();
      await tester.pumpAndSettle();

      expect(find.text(_cancelledMessage), findsOneWidget);
      expect(find.widgetWithText(StatusChip, 'Otkazana'), findsOneWidget);
    });

    testWidgets('istekla sesija vodi na prijavu', (tester) async {
      final backend = myReservationsBackend()
        ..responses['POST $_cancelPath'] = (_) => http.Response('', 401);
      await _openDetails(tester, backend);
      await _openDialog(tester);
      await tester.tap(_dialogButton);
      await tester.pumpAndSettle();
      expect(find.text('Zaboravljena lozinka?'), findsOneWidget);
    });
  });
}
