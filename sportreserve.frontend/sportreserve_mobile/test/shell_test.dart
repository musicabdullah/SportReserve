import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';
import 'package:sportreserve_mobile/app.dart';

import 'support/auth_overrides.dart';

Future<void> _pumpApp(WidgetTester tester) async {
  await tester.pumpWidget(
    ProviderScope(overrides: loggedInOverrides(), child: const MobileApp()),
  );
  await tester.pumpAndSettle();
}

Finder _header(String title) =>
    find.descendant(of: find.byType(AppBar), matching: find.text(title));

final Finder _homeTitle = find.text('Pronađi i rezerviši termin');

void main() {
  setUpAll(initializeAppFormatting);

  testWidgets('donja navigacija ima tri taba', (tester) async {
    await _pumpApp(tester);

    final bar = find.byType(NavigationBar);
    for (final title in ['Objekti', 'Rezervacije', 'Profil']) {
      expect(
        find.descendant(of: bar, matching: find.text(title)),
        findsOneWidget,
      );
    }
  });

  testWidgets('početni tab su objekti s teal zaglavljem', (tester) async {
    await _pumpApp(tester);

    expect(find.text('Dobro došli, Amra'), findsOneWidget);
    final header = tester.widget<ColoredBox>(
      find.ancestor(of: _homeTitle, matching: find.byType(ColoredBox)).first,
    );
    expect(header.color, SrColors.light.primary);
  });

  testWidgets('tap na tab mijenja zaglavlje i povratak radi', (tester) async {
    await _pumpApp(tester);

    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    expect(_header('Profil'), findsOneWidget);

    await tester.tap(find.text('Objekti'));
    await tester.pumpAndSettle();
    expect(_homeTitle, findsOneWidget);
  });
}
