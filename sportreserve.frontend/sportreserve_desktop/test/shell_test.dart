import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';
import 'package:sportreserve_desktop/app.dart';
import 'package:sportreserve_desktop/features/reports/presentation/reports_page.dart';
import 'package:sportreserve_desktop/shell/navigation_items.dart';

import 'support/auth_overrides.dart';

Future<void> _pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1440, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(overrides: loggedInOverrides(), child: const DesktopApp()),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(initializeAppFormatting);

  testWidgets('meni ima sve grupe i stavke iz mockupa', (tester) async {
    await _pumpApp(tester);

    for (final group in [
      'PREGLED',
      'POSLOVANJE',
      'REFERENTNI PODACI',
      'ANALIZA',
    ]) {
      expect(find.text(group), findsOneWidget);
    }
    expect(navigationItems, hasLength(10));
    for (final item in navigationItems.skip(1)) {
      expect(find.text(item.title), findsOneWidget);
    }
  });

  testWidgets('početna stranica je Dashboard', (tester) async {
    await _pumpApp(tester);

    // Naslov u gornjoj traci i stavka u meniju.
    expect(find.text('Dashboard'), findsNWidgets(2));
    expect(find.text('Pregled sistema'), findsOneWidget);
  });

  testWidgets('klik na stavku otvara njenu stranicu i označava je', (
    tester,
  ) async {
    await _pumpApp(tester);

    await tester.tap(find.text('Izvještaji'));
    await tester.pumpAndSettle();

    expect(find.text('Izvještaji'), findsNWidgets(2));
    expect(find.byType(ReportsPage), findsOneWidget);
    final selected = tester.widget<Material>(
      find
          .ancestor(
            of: find.byIcon(Icons.picture_as_pdf_outlined),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(selected.color, SrColors.light.primary);
  });

  testWidgets('svaka stavka menija ima ekran', (tester) async {
    await _pumpApp(tester);

    for (final item in navigationItems) {
      await tester.tap(find.byIcon(item.icon).first);
      await tester.pumpAndSettle();
      // Bez ekrana ruter baci StateError.
      expect(tester.takeException(), isNull, reason: item.title);
    }
  });
}
