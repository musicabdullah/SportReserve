import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';
import 'package:sportreserve_desktop/app.dart';

import 'support/auth_overrides.dart';
import 'support/dashboard_fixtures.dart';

Future<void> _pumpApp(
  WidgetTester tester, {
  required SessionStorage storage,
  required MockClientHandler handler,
}) async {
  tester.view.physicalSize = const Size(1440, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: authOverrides(storage: storage, handler: handler),
      child: const DesktopApp(),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _field(String label) => find.descendant(
  of: find.ancestor(of: find.text(label), matching: find.byType(Column)).first,
  matching: find.byType(TextFormField),
);

Future<void> _login(WidgetTester tester) async {
  await tester.enterText(_field('EMAIL ILI KORISNIČKO IME'), 'desktop');
  await tester.enterText(_field('LOZINKA'), 'test');
  await tester.tap(find.widgetWithText(FilledButton, 'Prijava'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(initializeAppFormatting);

  testWidgets('bez sesije otvara se prijava', (tester) async {
    await _pumpApp(
      tester,
      storage: MemorySessionStorage(),
      handler: (_) async => fail('Bez sesije nema poziva API-ja'),
    );

    expect(find.text('ADMINISTRACIJA'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Prijava'), findsOneWidget);
    expect(find.text('Dashboard'), findsNothing);
  });

  testWidgets('uspješna prijava otvara Dashboard s "Administrator | Odjava"', (
    tester,
  ) async {
    final storage = MemorySessionStorage();
    await _pumpApp(
      tester,
      storage: storage,
      handler: (request) async => request.url.path == '/admin/dashboard'
          ? jsonResponse(dashboardJson(), 200)
          : jsonResponse({
              'token': 'novi',
              'expiresUtc': DateTime.now()
                  .toUtc()
                  .add(const Duration(hours: 1))
                  .toIso8601String(),
              'user': adminJson,
            }, 200),
    );

    await _login(tester);

    expect(find.text('Pregled sistema'), findsOneWidget);
    expect(find.text('Administrator'), findsOneWidget);
    expect(find.text('Odjava'), findsOneWidget);
    expect(storage.token?.token, 'novi');
  });

  testWidgets('korisnik mobilne aplikacije dobija poruku backenda', (
    tester,
  ) async {
    await _pumpApp(
      tester,
      storage: MemorySessionStorage(),
      handler: (_) async => jsonResponse({
        'message': 'Desktop aplikaciju mogu koristiti samo administratori.',
      }, 403),
    );

    await _login(tester);

    expect(
      find.text('Desktop aplikaciju mogu koristiti samo administratori.'),
      findsOneWidget,
    );
    expect(find.text('ADMINISTRACIJA'), findsOneWidget);
  });

  testWidgets('odjava opoziva token i vraća na prijavu', (tester) async {
    final storage = MemorySessionStorage(validToken());
    final paths = <String>[];
    await _pumpApp(
      tester,
      storage: storage,
      handler: (request) async {
        paths.add(request.url.path);
        return switch (request.url.path) {
          '/users/me' => jsonResponse(adminJson, 200),
          '/admin/dashboard' => jsonResponse(dashboardJson(), 200),
          _ => http.Response('', 204),
        };
      },
    );

    await tester.tap(find.text('Odjava'));
    await tester.pumpAndSettle();

    expect(paths, ['/users/me', '/admin/dashboard', '/auth/logout']);
    expect(storage.token, isNull);
    expect(find.widgetWithText(FilledButton, 'Prijava'), findsOneWidget);
  });

  testWidgets('opozvan token pri startu vodi na prijavu', (tester) async {
    await _pumpApp(
      tester,
      storage: MemorySessionStorage(validToken()),
      handler: (_) async => http.Response('', 401),
    );

    expect(find.widgetWithText(FilledButton, 'Prijava'), findsOneWidget);
  });

  testWidgets('nedostupan server pri startu nudi ponovni pokušaj', (
    tester,
  ) async {
    var online = false;
    await _pumpApp(
      tester,
      storage: MemorySessionStorage(validToken()),
      handler: (request) async {
        if (!online) throw http.ClientException('Connection refused');
        return request.url.path == '/admin/dashboard'
            ? jsonResponse(dashboardJson(), 200)
            : jsonResponse(adminJson, 200);
      },
    );

    expect(find.text(ApiClient.unavailableMessage), findsOneWidget);

    online = true;
    await tester.tap(find.text('Pokušaj ponovo'));
    await tester.pumpAndSettle();

    expect(find.text('Pregled sistema'), findsOneWidget);
  });
}
