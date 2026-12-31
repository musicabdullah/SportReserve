import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';
import 'package:sportreserve_desktop/features/reports/data/report_document.dart';
import 'package:sportreserve_desktop/features/reports/data/report_output.dart';
import 'package:sportreserve_desktop/features/reports/presentation/reports_page.dart';
import 'package:sportreserve_desktop/features/schedule/data/local_time.dart';
import 'package:sportreserve_desktop/widgets/picker_fields.dart';

import 'support/auth_overrides.dart';
import 'support/facility_fixtures.dart';
import 'support/fake_backend.dart';
import 'support/report_fixtures.dart';

const String _bySport = '/admin/reports/reservations-by-sport';
const String _byFacility = '/admin/reports/value-by-facility';

class _FakeOutput extends ReportOutput {
  final shown = <Uint8List>[];
  final saved = <(Uint8List, String)>[];
  final printed = <Uint8List>[];
  bool isCancelled = false;
  bool fileExists = false;
  Exception? failure;

  @override
  Future<Uint8List> build(ReportDocument document) async {
    if (failure case final failure?) throw failure;
    return super.build(document);
  }

  @override
  Widget preview(Uint8List bytes) {
    shown.add(bytes);
    return const Text('PDF pregled');
  }

  @override
  Future<bool> save(
    Uint8List bytes,
    String fileName, {
    required Future<bool> Function() confirmReplace,
  }) async {
    if (failure case final failure?) throw failure;
    if (isCancelled || fileExists && !await confirmReplace()) return false;
    saved.add((bytes, fileName));
    return true;
  }

  @override
  Future<void> printDocument(Uint8List bytes, String name) async {
    if (failure case final failure?) throw failure;
    printed.add(bytes);
  }
}

void main() {
  setUpAll(initializeAppFormatting);

  late FakeBackend backend;
  late _FakeOutput output;

  setUp(() {
    backend = FakeBackend();
    output = _FakeOutput();
    stubLookups(backend);
    backend.responses['GET $_bySport'] = (_) =>
        jsonResponse(sportReportJson(), 200);
    backend.responses['GET $_byFacility'] = (_) =>
        jsonResponse(facilityReportJson(), 200);
  });

  Future<void> openPage(WidgetTester tester) => pumpDesktopPage(
    tester,
    backend,
    ProviderScope(
      overrides: [reportOutputProvider.overrideWithValue(output)],
      child: const ReportsPage(),
    ),
  );

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<void> showPreview(WidgetTester tester) =>
      tapText(tester, 'Prikaži pregled');

  bool isEnabled(WidgetTester tester, String label) => tester
      .widget<ButtonStyleButton>(
        find.ancestor(
          of: find.text(label),
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        ),
      )
      .enabled;

  DatePickerField dateField(WidgetTester tester, String label) => tester.widget(
    find.byWidgetPredicate((w) => w is DatePickerField && w.label == label),
  );

  testWidgets('pregled traži tekući mjesec za sve gradove', (tester) async {
    await openPage(tester);
    expect(backend.sent('GET', _bySport), isEmpty);
    expect(isEnabled(tester, 'Preuzmi PDF'), isFalse);
    expect(isEnabled(tester, 'Štampaj'), isFalse);
    expect(
      find.byTooltip('Prvo prikažite pregled izvještaja.'),
      findsNWidgets(2),
    );

    await showPreview(tester);

    final now = today();
    expect(backend.sent('GET', _bySport).single.url.queryParameters, {
      'dateFrom': dateJson(DateTime(now.year, now.month)),
      'dateTo': dateJson(DateTime(now.year, now.month + 1, 0)),
    });
    expect(find.text('PDF pregled'), findsOneWidget);
    expect(isEnabled(tester, 'Preuzmi PDF'), isTrue);
    expect(isEnabled(tester, 'Štampaj'), isTrue);
  });

  testWidgets('drugi izvještaj i grad idu u upit', (tester) async {
    await openPage(tester);
    await tapText(tester, 'Vrijednost rezervacija po objektima');
    await tapText(tester, 'Svi gradovi');
    await tester.tap(find.text('Mostar').last);
    await tester.pumpAndSettle();

    await showPreview(tester);

    expect(backend.sent('GET', _bySport), isEmpty);
    expect(
      backend.sent('GET', _byFacility).single.url.queryParameters['cityId'],
      '11',
    );
  });

  testWidgets('izmjena parametra briše pregled', (tester) async {
    await openPage(tester);
    await showPreview(tester);

    await tapText(tester, 'Vrijednost rezervacija po objektima');

    expect(find.text('PDF pregled'), findsNothing);
    expect(isEnabled(tester, 'Preuzmi PDF'), isFalse);
    expect(isEnabled(tester, 'Štampaj'), isFalse);
  });

  testWidgets('odgovor za ranije parametre se odbacuje', (tester) async {
    await openPage(tester);
    final response = Completer<http.Response>();
    backend.responses['GET $_bySport'] = (_) => response.future;
    await tester.tap(find.text('Prikaži pregled'));
    await tester.pump();
    expect(isEnabled(tester, 'Prikaži pregled'), isFalse);

    await tester.tap(find.text('Vrijednost rezervacija po objektima'));
    response.complete(jsonResponse(sportReportJson(), 200));
    await tester.pumpAndSettle();

    expect(find.text('PDF pregled'), findsNothing);
    expect(isEnabled(tester, 'Preuzmi PDF'), isFalse);
    expect(isEnabled(tester, 'Prikaži pregled'), isTrue);
  });

  testWidgets('neispravan period se ne šalje', (tester) async {
    await openPage(tester);
    final from = dateField(tester, 'Datum od').value!;
    dateField(
      tester,
      'Datum do',
    ).onChanged(from.subtract(const Duration(days: 1)));
    await tester.pumpAndSettle();

    expect(
      find.text('Datum "do" ne može biti prije datuma "od".'),
      findsOneWidget,
    );
    expect(isEnabled(tester, 'Prikaži pregled'), isFalse);
  });

  testWidgets('greška backenda za period je ispod polja', (tester) async {
    backend.responses['GET $_bySport'] = (_) => jsonResponse({
      'message': 'Podaci nisu ispravni.',
      'errors': {
        'dateTo': ['Period može imati najviše 366 dana.'],
      },
    }, 400);
    await openPage(tester);
    await showPreview(tester);

    expect(find.text('Period može imati najviše 366 dana.'), findsOneWidget);
    expect(isEnabled(tester, 'Prikaži pregled'), isFalse);

    final field = dateField(tester, 'Datum do');
    field.onChanged(field.value!);
    await tester.pumpAndSettle();
    expect(find.text('Period može imati najviše 366 dana.'), findsNothing);
  });

  testWidgets('greška servera nudi ponovni pokušaj', (tester) async {
    backend.responses['GET $_bySport'] = (_) =>
        jsonResponse({'message': 'Greška na serveru.'}, 500);
    await openPage(tester);
    await showPreview(tester);
    expect(find.text('Greška na serveru.'), findsOneWidget);

    backend.responses['GET $_bySport'] = (_) =>
        jsonResponse(sportReportJson(), 200);
    await tapText(tester, 'Pokušaj ponovo');

    expect(find.text('PDF pregled'), findsOneWidget);
  });

  testWidgets('prazan izvještaj se ne može sačuvati ni štampati', (
    tester,
  ) async {
    backend.responses['GET $_bySport'] = (_) =>
        jsonResponse(sportReportJson(empty: true), 200);
    await openPage(tester);
    await showPreview(tester);

    expect(
      find.text('Nema rezervacija za odabrane parametre.'),
      findsOneWidget,
    );
    expect(isEnabled(tester, 'Preuzmi PDF'), isFalse);
    expect(isEnabled(tester, 'Štampaj'), isFalse);
    expect(
      find.byTooltip('Nema podataka za odabrane parametre.'),
      findsNWidgets(2),
    );
  });

  testWidgets('izvještaj bez uračunatih rezervacija ima svoju poruku', (
    tester,
  ) async {
    backend.responses['GET $_byFacility'] = (_) =>
        jsonResponse(facilityReportJson(rowCount: 0), 200);
    await openPage(tester);
    await tapText(tester, 'Vrijednost rezervacija po objektima');
    await showPreview(tester);

    expect(
      find.textContaining('koje se uračunavaju u vrijednost'),
      findsOneWidget,
    );
  });

  testWidgets('neuspjela izrada PDF-a nudi ponovni pokušaj', (tester) async {
    output.failure = Exception('font');
    await openPage(tester);
    await showPreview(tester);

    expect(
      find.text('Izvještaj nije moguće pripremiti. Pokušajte ponovo.'),
      findsOneWidget,
    );
    output.failure = null;
    await tapText(tester, 'Pokušaj ponovo');
    expect(find.text('PDF pregled'), findsOneWidget);
  });

  testWidgets('čuva se i štampa dokument iz pregleda', (tester) async {
    await openPage(tester);
    await showPreview(tester);

    await tapText(tester, 'Štampaj');
    expect(output.printed.single, same(output.shown.single));
    expect(find.byType(SnackBar), findsNothing);

    await tapText(tester, 'Preuzmi PDF');
    final (bytes, name) = output.saved.single;
    // Čuvanje i štampa ne crtaju pregled ponovo.
    expect(bytes, same(output.shown.single));
    expect(name, 'rezervacije-po-sportu_2026-12-01_2026-12-31.pdf');
    expect(find.text('Izvještaj je sačuvan.'), findsOneWidget);
  });

  testWidgets('odustajanje od čuvanja ne javlja ništa', (tester) async {
    output.isCancelled = true;
    await openPage(tester);
    await showPreview(tester);

    await tapText(tester, 'Preuzmi PDF');

    expect(find.byType(SnackBar), findsNothing);
    expect(isEnabled(tester, 'Preuzmi PDF'), isTrue);
  });

  testWidgets('postojeći fajl se mijenja tek uz potvrdu', (tester) async {
    output.fileExists = true;
    await openPage(tester);
    await showPreview(tester);

    await tapText(tester, 'Preuzmi PDF');
    await tapText(tester, 'Odustani');
    expect(output.saved, isEmpty);
    expect(find.byType(SnackBar), findsNothing);

    await tapText(tester, 'Preuzmi PDF');
    await tapText(tester, 'Zamijeni');
    expect(output.saved, hasLength(1));
    expect(find.text('Izvještaj je sačuvan.'), findsOneWidget);
  });

  for (final (label, message) in [
    ('Preuzmi PDF', 'Izvještaj nije sačuvan.'),
    ('Štampaj', 'Štampanje nije uspjelo.'),
  ]) {
    testWidgets('$label: neuspjeh javlja poruku', (tester) async {
      await openPage(tester);
      await showPreview(tester);
      output.failure = const FileSystemException('zaključan');

      await tapText(tester, label);

      expect(find.textContaining(message), findsOneWidget);
      expect(isEnabled(tester, label), isTrue);
    });
  }
}
