import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';
import 'package:sportreserve_desktop/features/reports/data/report_output.dart';
import 'package:sportreserve_desktop/features/reports/presentation/reports_page.dart';

import 'support/auth_overrides.dart';
import 'support/facility_fixtures.dart';
import 'support/fake_backend.dart';
import 'support/report_fixtures.dart';

class _FakeOutput extends ReportOutput {
  @override
  Widget preview(Uint8List bytes) => const Text('PDF pregled');
}

// Zaseban fajl: pravi font se učita za cijeli proces testa, a testni ima previše široke znakove
// da bi se provjerilo šta stvarno stane u prozor.
void main() {
  setUpAll(() async {
    await initializeAppFormatting();
    final roboto = FontLoader('Roboto')
      ..addFont(rootBundle.load('assets/fonts/Roboto-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Roboto-Bold.ttf'));
    await roboto.load();
  });

  // Prozor aplikacije se otvara na 1440 px; 1366 px je čest laptop.
  for (final windowWidth in [1366.0, 1440.0, 1920.0]) {
    testWidgets(
      'na ${windowWidth.toInt()} px datumi i dugmad su u jednom redu',
      (tester) async {
        final backend = FakeBackend();
        stubLookups(backend);
        backend.responses['GET /admin/reports/reservations-by-sport'] = (_) =>
            jsonResponse(sportReportJson(), 200);

        await pumpDesktopPage(
          tester,
          backend,
          ProviderScope(
            overrides: [reportOutputProvider.overrideWithValue(_FakeOutput())],
            child: const ReportsPage(),
          ),
          size: Size(windowWidth - AppSpacing.sidebarWidth, 700),
        );
        await tester.ensureVisible(find.text('Prikaži pregled'));
        await tester.tap(find.text('Prikaži pregled'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('PDF pregled'), findsOneWidget);
        final dates = find.textContaining(RegExp(r'^\d{2}\.\d{2}\.\d{4}\.$'));
        expect(dates, findsNWidgets(2));
        for (final text in [
          dates.first,
          dates.last,
          find.text('Preuzmi PDF'),
          find.text('Štampaj'),
        ]) {
          final paragraph = tester.renderObject<RenderBox>(text);
          final style = tester.widget<Text>(text).style;
          expect(
            paragraph.size.height,
            lessThan(2 * (style?.fontSize ?? 16)),
            reason: 'prelomljen tekst',
          );
        }
      },
    );
  }
}
