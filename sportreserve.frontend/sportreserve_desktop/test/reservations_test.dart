import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';
import 'package:sportreserve_desktop/features/reservations/presentation/reservation_list_page.dart';
import 'package:sportreserve_desktop/features/schedule/data/local_time.dart';
import 'package:sportreserve_desktop/widgets/picker_fields.dart';

import 'support/auth_overrides.dart';
import 'support/facility_fixtures.dart';
import 'support/fake_backend.dart';
import 'support/reservation_fixtures.dart';
import 'support/schedule_fixtures.dart';

void main() {
  setUpAll(initializeAppFormatting);

  late FakeBackend backend;
  final future = DateTime.now().toUtc().add(const Duration(days: 2));
  final past = DateTime.now().toUtc().subtract(const Duration(days: 2));

  setUp(() {
    backend = FakeBackend();
    backend.responses['GET /facilities'] = (_) => jsonResponse(
      pageJson([facilityJson(1, 'SC Neretva'), facilityJson(2, 'Arena')]),
      200,
    );
    backend.responses['GET /courts'] = (_) =>
        jsonResponse(pageJson([courtJson(5, 'Teren A')]), 200);
    backend.responses['GET /reservation-statuses'] = (_) =>
        jsonResponse(pageJson(statusesJson()), 200);
    backend.responses['GET /cancellation-reasons'] = (_) =>
        jsonResponse(pageJson([referenceJson(31, 'Kvar na terenu')]), 200);
    backend.responses['GET /admin/reservations'] = (_) =>
        jsonResponse(pageJson([reservationJson(7, start: future)]), 200);
    backend.responses['GET /admin/reservations/7'] = (_) =>
        jsonResponse(reservationDetailsJson(7, start: future), 200);
  });

  Map<String, String> lastListQuery() =>
      backend.sent('GET', '/admin/reservations').last.url.queryParameters;

  Future<void> openPage(
    WidgetTester tester, [
    Map<String, String> query = const {},
  ]) => pumpDesktopPage(
    tester,
    backend,
    ReservationListPage.fromQuery(query),
    // Panel s testnim fontom je dug, a dugmad akcija su na dnu.
    size: const Size(2400, 2400),
  );

  Future<void> selectReservation(WidgetTester tester) async {
    await tester.tap(find.text('R-2026-01482'));
    await tester.pumpAndSettle();
  }

  /// Dugme u panelu (ne u dijalogu potvrde s istim tekstom).
  Finder panelButton(String label) => find.ancestor(
    of: find.text(label).first,
    matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
  );

  Finder dialogButton(String label) =>
      find.descendant(of: find.byType(AlertDialog), matching: find.text(label));

  group('lista', () {
    testWidgets('prvi zahtjev je za tekući mjesec, bez statusa, a red '
        'pokazuje broj, objekat · teren, korisnika i status', (tester) async {
      await openPage(tester);

      final now = today();
      final query = lastListQuery();
      expect(query['dateFrom'], dateJson(DateTime(now.year, now.month)));
      expect(query['dateTo'], dateJson(DateTime(now.year, now.month + 1, 0)));
      expect(query.containsKey('reservationStatusId'), isFalse);
      expect(query['pageSize'], '20');
      expect(find.text('R-2026-01482'), findsOneWidget);
      expect(find.text('SC Neretva'), findsOneWidget);
      expect(find.text('Teren A'), findsOneWidget);
      expect(find.text('Amra Hodžić'), findsOneWidget);
      expect(find.text('Potvrđena'), findsOneWidget);
      expect(find.text('Svi (bez nepotvrđenih)'), findsOneWidget);
      expect(
        find.text('Odaberite rezervaciju u tabeli da vidite detalje.'),
        findsOneWidget,
      );
    });

    testWidgets('filteri šalju objekat, teren i status odmah, a korisnika tek '
        'na Enter', (tester) async {
      await openPage(tester);

      await selectOnPage(tester, 0, 'SC Neretva');
      expect(lastListQuery()['sportsFacilityId'], '1');
      expect(
        backend.sent('GET', '/courts').single.url.queryParameters,
        containsPair('sportsFacilityId', '1'),
      );

      await selectOnPage(tester, 1, 'Teren A');
      expect(lastListQuery()['courtId'], '5');

      await selectOnPage(tester, 2, 'Na čekanju');
      expect(lastListQuery()['reservationStatusId'], '1');

      final requests = backend.sent('GET', '/admin/reservations').length;
      await tester.enterText(find.byType(TextField).first, 'amra');
      await tester.pump();
      expect(backend.sent('GET', '/admin/reservations'), hasLength(requests));
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(lastListQuery()['fts'], 'amra');
    });

    testWidgets('statusi filtera su i neaktivni, jer i oni imaju rezervacije', (
      tester,
    ) async {
      await openPage(tester);

      await tester.tap(pageDropdowns().at(2));
      await tester.pumpAndSettle();
      expect(find.text('Stari status').last, findsOneWidget);
    });

    testWidgets('link iz blokade predfiltrira objekat, teren i dan', (
      tester,
    ) async {
      await openPage(tester, {
        'facilityId': '1',
        'courtId': '5',
        'date': '2026-12-28',
      });

      final query = backend
          .sent('GET', '/admin/reservations')
          .first
          .url
          .queryParameters;
      expect(query['sportsFacilityId'], '1');
      expect(query['courtId'], '5');
      expect(query['dateFrom'], '2026-12-28');
      expect(query['dateTo'], '2026-12-28');
      // Izbor u filteru i red u tabeli.
      expect(find.text('SC Neretva'), findsNWidgets(2));
      expect(find.text('Teren A'), findsNWidgets(2));
    });

    testWidgets('neispravan link daje zadani filter', (tester) async {
      await openPage(tester, {'courtId': '5', 'date': 'abc', 'id': 'abc'});

      final now = today();
      final query = lastListQuery();
      expect(query.containsKey('courtId'), isFalse);
      expect(query['dateFrom'], dateJson(DateTime(now.year, now.month)));
    });
  });

  group('lista i opcije', () {
    testWidgets('period s krajem prije početka se ne šalje', (tester) async {
      await openPage(tester, {'date': '2026-12-28'});
      final requests = backend.sent('GET', '/admin/reservations').length;

      await tester.tap(find.byType(DatePickerField).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('10'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextButton).last);
      await tester.pumpAndSettle();

      expect(
        find.text('Datum "do" ne može biti prije datuma "od".'),
        findsOneWidget,
      );
      expect(backend.sent('GET', '/admin/reservations'), hasLength(requests));
    });

    testWidgets('neuspjelo učitavanje opcija nudi ponovni pokušaj, a panel ne '
        'tvrdi da statusa nema', (tester) async {
      final statuses = backend.responses['GET /reservation-statuses']!;
      backend.responses['GET /reservation-statuses'] = (_) =>
          jsonResponse({'message': 'Greška na serveru.'}, 500);
      backend.responses['GET /admin/reservations/7'] = (_) => jsonResponse(
        reservationDetailsJson(
          7,
          start: past,
          statusId: 3,
          statusName: 'Završena',
          statusCode: 'Completed',
        ),
        200,
      );
      await openPage(tester);
      await selectReservation(tester);
      expect(find.text('Statusi još nisu učitani.'), findsOneWidget);

      backend.responses['GET /reservation-statuses'] = statuses;
      await tester.tap(find.text('Pokušaj ponovo'));
      await tester.pumpAndSettle();

      expect(find.text('Pokušaj ponovo'), findsNothing);
      expect(find.text('Statusi još nisu učitani.'), findsNothing);
      expect(find.text('Dodijeli status'), findsOneWidget);
    });
  });

  group('panel', () {
    testWidgets('klik na red prikazuje detalj, historiju i obavještenja', (
      tester,
    ) async {
      backend.responses['GET /admin/reservations/7'] = (_) => jsonResponse(
        reservationDetailsJson(
          7,
          start: past,
          statusId: 3,
          statusName: 'Završena',
          statusCode: 'Completed',
          statusColor: '#15803D',
        ),
        200,
      );
      await openPage(tester);
      await selectReservation(tester);

      expect(find.text('SC Neretva, Mostar'), findsOneWidget);
      expect(find.text('Teren A · Mali fudbal'), findsOneWidget);
      expect(find.text('60,00 KM'), findsOneWidget);
      expect(find.text('Donosimo svoje lopte'), findsOneWidget);
      expect(find.text('HISTORIJA STATUSA'), findsOneWidget);
      expect(find.text('Promijenio: Sistem'), findsOneWidget);
      expect(find.text('Razlog: Termin je završen'), findsOneWidget);
      expect(find.text('Potvrda rezervacije · Poslan'), findsOneWidget);
    });

    testWidgets('otkazivanje traži razlog i potvrdu, pa panel i tabela '
        'pokazuju novo stanje', (tester) async {
      backend.responses['POST /admin/reservations/7/cancel'] = (_) =>
          jsonResponse(
            reservationDetailsJson(
              7,
              start: future,
              statusId: 4,
              statusName: 'Otkazana',
              statusCode: 'Cancelled',
              statusColor: '#B91C1C',
            ),
            200,
          );
      await openPage(tester);
      await selectReservation(tester);

      await tester.tap(panelButton('Otkaži rezervaciju'));
      await tester.pumpAndSettle();
      expect(find.text('Razlog otkazivanja je obavezan.'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);

      await selectOnPage(tester, 3, 'Kvar na terenu');
      await tester.tap(panelButton('Otkaži rezervaciju'));
      await tester.pumpAndSettle();
      await tester.tap(dialogButton('Odustani'));
      await tester.pumpAndSettle();
      expect(backend.sent('POST', '/admin/reservations/7/cancel'), isEmpty);

      final listRequests = backend.sent('GET', '/admin/reservations').length;
      await tester.tap(panelButton('Otkaži rezervaciju'));
      await tester.pumpAndSettle();
      await tester.tap(dialogButton('Otkaži rezervaciju'));
      await tester.pumpAndSettle();

      expect(
        jsonDecode(
          backend.sent('POST', '/admin/reservations/7/cancel').single.body,
        ),
        {'cancellationReasonId': 31},
      );
      expect(
        find.text(
          'Rezervacija R-2026-01482 je otkazana. Korisnik će dobiti email.',
        ),
        findsOneWidget,
      );
      expect(find.text('Otkazana'), findsWidgets);
      expect(
        find.text('Otkazati se može samo potvrđena predstojeća rezervacija.'),
        findsOneWidget,
      );
      expect(
        backend.sent('GET', '/admin/reservations').length,
        listRequests + 1,
      );
    });

    testWidgets('otkazana rezervacija ima onemogućeno dugme s razlogom', (
      tester,
    ) async {
      backend.responses['GET /admin/reservations/7'] = (_) => jsonResponse(
        reservationDetailsJson(
          7,
          start: future,
          statusId: 4,
          statusName: 'Otkazana',
          statusCode: 'Cancelled',
        ),
        200,
      );
      await openPage(tester);
      await selectReservation(tester);

      final button = tester.widget<OutlinedButton>(
        panelButton('Otkaži rezervaciju'),
      );
      expect(button.onPressed, isNull);
      expect(
        find.text('Otkazati se može samo potvrđena predstojeća rezervacija.'),
        findsOneWidget,
      );
    });

    testWidgets('potvrđena rezervacija čiji je termin počeo se ne otkazuje', (
      tester,
    ) async {
      backend.responses['GET /admin/reservations/7'] = (_) =>
          jsonResponse(reservationDetailsJson(7, start: past), 200);
      await openPage(tester);
      await selectReservation(tester);

      expect(
        find.text('Termin je već počeo, pa se rezervacija ne može otkazati.'),
        findsOneWidget,
      );
      expect(find.text('Razlog otkazivanja'), findsNothing);
    });

    testWidgets('konflikt prikazuje poruku backenda i ponovo učitava detalj', (
      tester,
    ) async {
      backend.responses['POST /admin/reservations/7/cancel'] = (_) =>
          jsonResponse({
            'message':
                'Rezervaciju je u međuvremenu promijenio neko drugi. '
                'Osvježite prikaz.',
          }, 409);
      await openPage(tester);
      await selectReservation(tester);

      await selectOnPage(tester, 3, 'Kvar na terenu');
      final listRequests = backend.sent('GET', '/admin/reservations').length;
      await tester.tap(panelButton('Otkaži rezervaciju'));
      await tester.pumpAndSettle();
      await tester.tap(dialogButton('Otkaži rezervaciju'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Rezervaciju je u međuvremenu promijenio neko drugi. '
          'Osvježite prikaz.',
        ),
        findsOneWidget,
      );
      expect(backend.sent('GET', '/admin/reservations/7'), hasLength(2));
      expect(
        backend.sent('GET', '/admin/reservations'),
        hasLength(listRequests + 1),
      );
    });

    testWidgets('dok otkazivanje traje drugi red se ne može izabrati', (
      tester,
    ) async {
      backend.responses['GET /admin/reservations'] = (_) => jsonResponse(
        pageJson([
          reservationJson(7, start: future),
          reservationJson(8, start: future, number: 'R-2026-01483'),
        ]),
        200,
      );
      final answer = Completer<http.Response>();
      backend.responses['POST /admin/reservations/7/cancel'] = (_) =>
          answer.future;
      await openPage(tester);
      await selectReservation(tester);
      await selectOnPage(tester, 3, 'Kvar na terenu');
      await tester.tap(panelButton('Otkaži rezervaciju'));
      await tester.pumpAndSettle();
      await tester.tap(dialogButton('Otkaži rezervaciju'));
      // Indikator u dugmetu se stalno vrti, pa pumpAndSettle ovdje ne bi završio.
      await tester.pump(const Duration(seconds: 1));

      await tester.tap(find.text('R-2026-01483'));
      await tester.pump();
      expect(backend.sent('GET', '/admin/reservations/8'), isEmpty);

      answer.complete(
        jsonResponse(
          reservationDetailsJson(
            7,
            start: future,
            statusId: 4,
            statusName: 'Otkazana',
            statusCode: 'Cancelled',
          ),
          200,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Rezervacija R-2026-01482 je otkazana. Korisnik će dobiti email.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('"Osvježi" ponovo učitava detalj, pa se vidi email koji je '
        'Worker poslao naknadno', (tester) async {
      final details = reservationDetailsJson(7, start: future);
      backend.responses['GET /admin/reservations/7'] = (_) =>
          jsonResponse({...details, 'notifications': const []}, 200);
      await openPage(tester);
      await selectReservation(tester);
      expect(find.text('Nema poslanih obavještenja.'), findsOneWidget);

      backend.responses['GET /admin/reservations/7'] = (_) =>
          jsonResponse(details, 200);
      await tester.tap(find.byTooltip('Osvježi'));
      await tester.pumpAndSettle();

      expect(find.text('Potvrda rezervacije · Poslan'), findsOneWidget);
    });

    testWidgets('bez aktivnih razloga nudi se dodavanje razloga iz modala', (
      tester,
    ) async {
      backend.responses['GET /cancellation-reasons'] = (_) =>
          jsonResponse(pageJson(const []), 200);
      await openPage(tester);
      await selectReservation(tester);

      expect(find.text('Dodaj razlog otkazivanja'), findsOneWidget);
    });

    testWidgets('završenoj se dodjeljuje dodatni status, bez sistemskih i '
        'neaktivnih u izboru', (tester) async {
      backend.responses['GET /admin/reservations/7'] = (_) => jsonResponse(
        reservationDetailsJson(
          7,
          start: past,
          statusId: 3,
          statusName: 'Završena',
          statusCode: 'Completed',
        ),
        200,
      );
      backend.responses['POST /admin/reservations/7/status'] = (_) =>
          jsonResponse(
            reservationDetailsJson(
              7,
              start: past,
              statusId: 5,
              statusName: 'Nije se pojavio',
              statusCode: null,
            ),
            200,
          );
      await openPage(tester);
      await selectReservation(tester);

      await tester.ensureVisible(pageDropdowns().at(3));
      await tester.pumpAndSettle();
      await tester.tap(pageDropdowns().at(3));
      await tester.pumpAndSettle();
      expect(find.text('Nije se pojavio').last, findsOneWidget);
      expect(find.text('Stari status'), findsNothing);
      // Samo pilula u panelu: sistemski status nije u izboru.
      expect(find.text('Završena'), findsOneWidget);
      await tester.tap(find.text('Nije se pojavio').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '  Nije došao  ');
      await tester.ensureVisible(find.text('Dodijeli status'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dodijeli status'));
      await tester.pumpAndSettle();
      await tester.tap(dialogButton('Dodijeli status'));
      await tester.pumpAndSettle();

      expect(
        jsonDecode(
          backend.sent('POST', '/admin/reservations/7/status').single.body,
        ),
        {'reservationStatusId': 5, 'note': 'Nije došao'},
      );
      expect(
        find.text(
          'Rezervaciji R-2026-01482 je dodijeljen status Nije se pojavio.',
        ),
        findsOneWidget,
      );
      expect(find.text('DODATNI STATUS'), findsNothing);
    });
  });
}
