import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';
import 'package:sportreserve_mobile/app.dart';
import 'package:sportreserve_mobile/features/reservations/data/court_slot.dart';
import 'package:sportreserve_mobile/features/reservations/presentation/date_strip.dart';
import 'package:sportreserve_mobile/features/reservations/presentation/slot_grid.dart';
import 'package:sportreserve_mobile/route_paths.dart';
import 'package:sportreserve_mobile/router.dart';

import 'support/auth_overrides.dart';
import 'support/fake_backend.dart';
import 'support/reservation_fixtures.dart';

const _slotsPath = '/courts/101/slots';
const _confirmPath = '/reservations/7/confirm';
const _cancelPath = '/reservations/7/cancel';
const _reservationPath = '/reservations/7';

final _continueButton = find.widgetWithText(FilledButton, 'Nastavi');
final _confirmButton = find.widgetWithText(FilledButton, 'Potvrdi rezervaciju');
final _summary = find.text('Sažetak rezervacije');

Future<void> _openSlots(
  WidgetTester tester,
  FakeBackend backend, {
  int? courtId = 101,
}) async {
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
  unawaited(
    ProviderScope.containerOf(tester.element(find.byType(MaterialApp)))
        .read(routerProvider)
        .push(facilitySlotsPath(1, courtId: courtId)),
  );
  await tester.pumpAndSettle();
}

Future<void> _openConfirm(WidgetTester tester, FakeBackend backend) async {
  await _openSlots(tester, backend);
  await tester.tap(find.text('19:00'));
  await tester.pump();
  await tester.tap(_continueButton);
  await tester.pumpAndSettle();
}

/// Otvara potvrdu kojoj je rok već istekao, prije prvog otkucaja tajmera.
Future<void> _openExpiredConfirm(
  WidgetTester tester,
  FakeBackend backend,
) async {
  backend.responses['POST /reservations'] = (_) =>
      jsonResponse(reservationJson(hold: Duration.zero), 201);
  await _openSlots(tester, backend);
  await tester.tap(find.text('19:00'));
  await tester.pump();
  await tester.tap(_continueButton);
  // Bez pumpAndSettle, da tajmer ne otkuca prije sljedećeg koraka testa.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

/// Potvrda sažetka i dijaloga.
Future<void> _confirm(WidgetTester tester) async {
  await tester.tap(_confirmButton);
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(FilledButton, 'Potvrdi'));
  await tester.pumpAndSettle();
}

CourtSlot? _selectedSlot(WidgetTester tester) =>
    tester.widget<SlotGrid>(find.byType(SlotGrid)).selected;

String _dateParam(DateTime date) => date.toIso8601String().substring(0, 10);

DateTime _day(int offset) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day + offset);
}

http.Response _error(int status, String message) =>
    jsonResponse({'message': message}, status);

void main() {
  setUpAll(initializeAppFormatting);

  group('termini', () {
    testWidgets('teren iz rute je izabran, a prvi dan je danas', (
      tester,
    ) async {
      final backend = bookingBackend();
      await _openSlots(tester, backend, courtId: 102);

      expect(find.text('Teren B – Košarka (60 min)'), findsOneWidget);
      expect(
        backend.sent('GET', '/courts/102/slots').single.url.queryParameters,
        {'date': _dateParam(_day(0))},
      );
    });

    testWidgets('bez terena u ruti izabran je prvi', (tester) async {
      final backend = bookingBackend();
      await _openSlots(tester, backend, courtId: null);

      expect(find.text('Teren A – Mali fudbal (60 min)'), findsOneWidget);
      expect(backend.sent('GET', _slotsPath), hasLength(1));
    });

    testWidgets('bira se samo slobodan termin', (tester) async {
      await _openSlots(tester, bookingBackend());

      for (final label in ['Slobodan', 'Zauzet', 'Blokiran', 'Odabran']) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.bySemanticsLabel('08:00, blokiran'), findsOneWidget);
      expect(find.bySemanticsLabel('10:00, zauzet'), findsOneWidget);

      await tester.tap(find.text('08:00'));
      await tester.tap(find.text('10:00'));
      await tester.pump();
      expect(_selectedSlot(tester), isNull);
      expect(tester.widget<FilledButton>(_continueButton).onPressed, isNull);

      await tester.tap(find.text('19:00'));
      await tester.pump();
      expect(find.bySemanticsLabel('19:00, odabran'), findsOneWidget);
      final start = tomorrowAt(19);
      expect(
        find.text(
          '${DateFormatter.weekdayShort(start)}, '
          '${DateFormatter.date(start)} · 19:00–20:00',
        ),
        findsOneWidget,
      );
      expect(find.text('60,00 KM'), findsOneWidget);
    });

    testWidgets('teren i datum učitavaju nove termine i brišu izbor', (
      tester,
    ) async {
      final backend = bookingBackend();
      await _openSlots(tester, backend);
      final dates = tester.widget<DateStrip>(find.byType(DateStrip)).dates;
      expect(dates, hasLength(31));
      expect(dates.last, _day(30));

      await tester.tap(find.text('19:00'));
      await tester.pump();
      await tester.tap(find.byKey(ValueKey(_day(2))));
      await tester.pumpAndSettle();
      expect(_selectedSlot(tester), isNull);
      expect(backend.sent('GET', _slotsPath).last.url.queryParameters, {
        'date': _dateParam(_day(2)),
      });

      await tester.tap(find.text('Teren A – Mali fudbal (60 min)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Teren C – Mali fudbal (60 min)').last);
      await tester.pumpAndSettle();
      expect(
        backend.sent('GET', '/courts/103/slots').single.url.queryParameters,
        {'date': _dateParam(_day(2))},
      );
    });

    testWidgets('zakašnjeli odgovor starog datuma ne prepiše novi', (
      tester,
    ) async {
      final backend = bookingBackend();
      await _openSlots(tester, backend);
      final late = Completer<http.Response>();
      backend.responses['GET $_slotsPath'] = (request) =>
          request.url.queryParameters['date'] == _dateParam(_day(1))
          ? late.future
          : jsonResponse([slotJson(12)], 200);

      await tester.tap(find.byKey(ValueKey(_day(1))));
      await tester.pump();
      await tester.tap(find.byKey(ValueKey(_day(2))));
      await tester.pumpAndSettle();
      late.complete(jsonResponse([slotJson(15)], 200));
      await tester.pumpAndSettle();

      expect(find.text('12:00'), findsOneWidget);
      expect(find.text('15:00'), findsNothing);
    });

    testWidgets('dan bez termina i greška imaju svoju poruku', (tester) async {
      final backend = bookingBackend()
        ..responses['GET $_slotsPath'] = (_) =>
            _error(404, 'Teren ne postoji.');
      await _openSlots(tester, backend);
      expect(find.text('Teren ne postoji.'), findsOneWidget);

      backend.responses['GET $_slotsPath'] = (_) =>
          jsonResponse(<Object?>[], 200);
      await tester.tap(find.text('Pokušaj ponovo'));
      await tester.pumpAndSettle();
      expect(
        find.text('Nema termina za izabrani dan. Izaberite drugi datum.'),
        findsOneWidget,
      );
    });

    testWidgets('"Nastavi" zadrži termin jednom i otvori sažetak', (
      tester,
    ) async {
      final backend = bookingBackend();
      final response = Completer<http.Response>();
      backend.responses['POST /reservations'] = (_) => response.future;
      await _openSlots(tester, backend);
      await tester.tap(find.text('19:00'));
      await tester.pump();

      await tester.tap(_continueButton);
      await tester.tap(_continueButton);
      await tester.pump();
      // Dok zahtjev traje izbor je zaključan.
      await tester.tap(find.text('18:00'), warnIfMissed: false);
      await tester.pump();
      expect(_selectedSlot(tester)!.startUtc, tomorrowAt(19).toUtc());
      response.complete(jsonResponse(reservationJson(), 201));
      await tester.pumpAndSettle();

      final sent = backend.sent('POST', '/reservations').single;
      expect(jsonDecode(sent.body), {
        'courtId': 101,
        'startUtc': tomorrowAt(19).toUtc().toIso8601String(),
      });
      final start = tomorrowAt(19);
      for (final text in [
        'Sažetak rezervacije',
        'SC Neretva',
        'Bulevar 12, Mostar',
        'Teren A',
        'Mali fudbal',
        '${DateFormatter.weekday(start)}, ${DateFormatter.date(start)}',
        '19:00–20:00 (60 min)',
        '60,00 KM',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(
        find.textContaining(RegExp(r'^Termin je zadržan još (10:00|09:\d\d)$')),
        findsOneWidget,
      );
      expect(
        find.textContaining('najkasnije 2 h prije početka'),
        findsOneWidget,
      );
    });

    testWidgets('zauzet termin: poruka i osvježena mreža', (tester) async {
      const message = 'Termin više nije dostupan. Osvježite termine.';
      final backend = bookingBackend()
        ..responses['POST /reservations'] = (_) => _error(409, message);
      await _openConfirm(tester, backend);

      expect(find.text(message), findsOneWidget);
      expect(_selectedSlot(tester), isNull);
      expect(backend.sent('GET', _slotsPath), hasLength(2));

      await tester.tap(find.text('18:00'));
      await tester.pump();
      expect(find.text(message), findsNothing);
    });

    testWidgets('previše rezervacija: poruka, a izbor ostaje', (tester) async {
      const message = 'Možete imati najviše 3 predstojeće rezervacije.';
      final backend = bookingBackend()
        ..responses['POST /reservations'] = (_) => _error(400, message);
      await _openConfirm(tester, backend);

      expect(find.text(message), findsOneWidget);
      expect(_selectedSlot(tester), isNotNull);
      expect(backend.sent('GET', _slotsPath), hasLength(1));
      expect(tester.widget<FilledButton>(_continueButton).onPressed, isNotNull);
    });
  });

  group('potvrda', () {
    testWidgets('šalje napomenu i prikaže potvrđenu rezervaciju', (
      tester,
    ) async {
      final backend = bookingBackend()
        ..responses['POST $_confirmPath'] = (_) => jsonResponse(
          reservationJson(status: 'Confirmed', note: 'Trebaju nam lopte'),
          200,
        );
      await _openConfirm(tester, backend);
      await tester.enterText(find.byType(TextFormField), 'Trebaju nam lopte');

      await tester.tap(_confirmButton);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Odustani').last);
      await tester.pumpAndSettle();
      expect(backend.sent('POST', _confirmPath), isEmpty);

      await _confirm(tester);
      expect(jsonDecode(backend.sent('POST', _confirmPath).single.body), {
        'note': 'Trebaju nam lopte',
      });
      expect(
        find.text(
          'Rezervacija R-2026-01482 je potvrđena. '
          'Potvrdu šaljemo na mobile@example.com.',
        ),
        findsOneWidget,
      );
      expect(find.widgetWithText(StatusChip, 'Potvrđena'), findsOneWidget);
      expect(find.text('Napomena'), findsOneWidget);
      expect(find.text('Trebaju nam lopte'), findsOneWidget);

      await tester.tap(find.text('Nazad na objekte'));
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(backend.sent('POST', _cancelPath), isEmpty);
    });

    testWidgets('Back poslije uspjeha vraća osvježenu mrežu', (tester) async {
      final backend = bookingBackend();
      await _openConfirm(tester, backend);
      await _confirm(tester);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(SlotGrid), findsOneWidget);
      expect(backend.sent('GET', _slotsPath), hasLength(2));
      expect(backend.sent('POST', _cancelPath), isEmpty);
    });

    testWidgets('preduga napomena: greška ispod polja, bez dijaloga', (
      tester,
    ) async {
      final backend = bookingBackend();
      await _openConfirm(tester, backend);
      await tester.enterText(find.byType(TextFormField), 'a' * 501);
      await tester.tap(_confirmButton);
      await tester.pumpAndSettle();

      expect(
        find.text('Napomena može imati najviše 500 znakova.'),
        findsOneWidget,
      );
      expect(find.byType(AlertDialog), findsNothing);
      expect(backend.sent('POST', _confirmPath), isEmpty);
    });

    testWidgets('409 vraća na osvježenu mrežu s porukom', (tester) async {
      const message = 'Vrijeme za potvrdu je isteklo.';
      final backend = bookingBackend()
        ..responses['POST $_confirmPath'] = ((_) => _error(409, message))
        ..responses['GET $_reservationPath'] = (_) =>
            jsonResponse(reservationJson(), 200);
      await _openConfirm(tester, backend);
      await _confirm(tester);

      expect(_summary, findsNothing);
      expect(find.text(message), findsOneWidget);
      expect(backend.sent('GET', _slotsPath), hasLength(2));
    });

    testWidgets('izgubljen odgovor: potvrđena rezervacija je uspjeh', (
      tester,
    ) async {
      final backend = bookingBackend()
        ..responses['POST $_confirmPath'] = ((_) =>
            throw http.ClientException('prekid'))
        ..responses['GET $_reservationPath'] = (_) =>
            jsonResponse(reservationJson(status: 'Confirmed'), 200);
      await _openConfirm(tester, backend);
      await _confirm(tester);

      expect(find.text('Rezervacija potvrđena'), findsOneWidget);
    });

    testWidgets('bez mreže greška ostaje i potvrda se može ponoviti', (
      tester,
    ) async {
      final backend = bookingBackend();
      final success = backend.responses['POST $_confirmPath']!;
      backend.responses['POST $_confirmPath'] = (_) =>
          throw http.ClientException('prekid');
      backend.responses['GET $_reservationPath'] = (_) =>
          jsonResponse(reservationJson(), 200);
      await _openConfirm(tester, backend);
      await _confirm(tester);
      expect(find.text(ApiClient.unavailableMessage), findsOneWidget);

      backend.responses['POST $_confirmPath'] = success;
      await _confirm(tester);
      expect(find.text('Rezervacija potvrđena'), findsOneWidget);
    });

    testWidgets('otkazana u međuvremenu vraća na mrežu', (tester) async {
      final backend = bookingBackend()
        ..responses['POST $_confirmPath'] = ((_) =>
            _error(400, 'Prelaz nije dozvoljen.'))
        ..responses['GET $_reservationPath'] = (_) =>
            jsonResponse(reservationJson(status: 'Cancelled'), 200);
      await _openConfirm(tester, backend);
      await _confirm(tester);

      expect(_summary, findsNothing);
      expect(
        find.text('Rezervacija više nije na čekanju. Izaberite termin ponovo.'),
        findsOneWidget,
      );
    });

    testWidgets('istekla sesija vodi na prijavu', (tester) async {
      final backend = bookingBackend()
        ..responses['POST $_confirmPath'] = (_) => http.Response('', 401);
      await _openConfirm(tester, backend);
      await _confirm(tester);

      expect(find.widgetWithText(FilledButton, 'Prijava'), findsOneWidget);
      expect(_summary, findsNothing);
      expect(backend.sent('GET', _reservationPath), isEmpty);
    });
  });

  group('istek i odustajanje', () {
    const expired = 'Vrijeme za potvrdu je isteklo. Izaberite termin ponovo.';

    testWidgets('istek zatvara potvrdu i ne šalje otkazivanje', (tester) async {
      final backend = bookingBackend()
        ..responses['POST /reservations'] = (_) =>
            jsonResponse(reservationJson(hold: Duration.zero), 201);
      await _openConfirm(tester, backend);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(_summary, findsNothing);
      expect(find.text(expired), findsOneWidget);
      expect(backend.sent('POST', _cancelPath), isEmpty);
      expect(backend.sent('GET', _slotsPath), hasLength(2));
    });

    testWidgets('istek čeka da se dijalog zatvori', (tester) async {
      final backend = bookingBackend();
      await _openExpiredConfirm(tester, backend);
      await tester.tap(_confirmButton);
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      expect(find.byType(AlertDialog), findsOneWidget);

      await tester.tap(find.widgetWithText(OutlinedButton, 'Odustani').last);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(_summary, findsNothing);
      expect(find.text(expired), findsOneWidget);
      expect(backend.sent('POST', _confirmPath), isEmpty);
    });

    for (final (title, second, expected) in [
      (
        'potvrđena rezervacija je uspjeh',
        () => jsonResponse(reservationJson(status: 'Confirmed'), 200),
        'Rezervacija potvrđena',
      ),
      (
        'nepotvrđena je istekla',
        () => jsonResponse(reservationJson(), 200),
        expired,
      ),
      (
        'bez mreže se ne tvrdi da je isteklo',
        () => throw http.ClientException('prekid'),
        'Nismo uspjeli provjeriti da li je rezervacija potvrđena. '
            'Pogledajte Moje rezervacije prije nego što izaberete novi termin.',
      ),
      (
        'istekla sesija vodi na prijavu',
        () => http.Response('', 401),
        'Zaboravljena lozinka?',
      ),
    ]) {
      testWidgets('istek poslije neizvjesne potvrde: $title', (tester) async {
        final backend = bookingBackend()
          ..responses['POST $_confirmPath'] = (_) =>
              throw http.ClientException('prekid');
        var reads = 0;
        backend.responses['GET $_reservationPath'] = (_) =>
            reads++ == 0 ? throw http.ClientException('prekid') : second();
        await _openExpiredConfirm(tester, backend);
        await _confirm(tester);
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();

        expect(reads, 2);
        expect(find.text(expected), findsOneWidget);
        expect(
          _summary,
          title.startsWith('potvrđena') ? findsOne : findsNothing,
        );
        expect(backend.sent('POST', _cancelPath), isEmpty);
      });
    }

    testWidgets('"Odustani" i Back otkazuju zadržani termin', (tester) async {
      final backend = bookingBackend();
      await _openConfirm(tester, backend);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Odustani'));
      await tester.pumpAndSettle();
      expect(_summary, findsNothing);
      expect(backend.sent('POST', _cancelPath), hasLength(1));
      expect(backend.sent('GET', _slotsPath), hasLength(2));

      await tester.tap(find.text('19:00'));
      await tester.pump();
      await tester.tap(_continueButton);
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(_summary, findsNothing);
      expect(find.byType(SlotGrid), findsOneWidget);
      expect(backend.sent('POST', _cancelPath), hasLength(2));
    });

    testWidgets('ekran se zatvara i kad otkazivanje ne uspije', (tester) async {
      final backend = bookingBackend()
        ..responses['POST $_cancelPath'] = ((_) =>
            throw http.ClientException('prekid'))
        ..responses['GET $_reservationPath'] = (_) =>
            throw http.ClientException('prekid');
      await _openConfirm(tester, backend);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Odustani'));
      await tester.pumpAndSettle();

      expect(_summary, findsNothing);
      expect(find.byType(SlotGrid), findsOneWidget);
    });
  });
}
