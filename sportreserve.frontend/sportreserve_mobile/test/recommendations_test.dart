import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_mobile/app.dart';
import 'package:sportreserve_mobile/features/facilities/presentation/facility_card.dart';
import 'package:sportreserve_mobile/features/facilities/presentation/recommendation_section.dart';
import 'package:sportreserve_mobile/features/reservations/data/my_reservations_changes.dart';

import 'support/auth_overrides.dart';
import 'support/facility_fixtures.dart';
import 'support/fake_backend.dart';

const _path = '/recommendations';
const _title = 'Preporučeno za tebe';

/// Backend koji redom vraća [names]; poslije posljednjeg ponavlja njega.
FakeBackend _backend([List<String> names = const ['Padel klub']]) {
  final backend = homeBackend();
  backend.responses['GET $_path'] = (_) {
    final call = backend.sent('GET', _path).length;
    final name = names[call > names.length ? names.length - 1 : call - 1];
    return jsonResponse([
      recommendationJson(7, name, ['Igraš: Padel', 'U tvom gradu: Mostar']),
    ], 200);
  };
  backend.responses['GET /facilities/public/7'] = (_) =>
      jsonResponse(facilityDetailsJson(id: 7, name: 'Padel klub'), 200);
  return backend;
}

Future<void> _pumpHome(WidgetTester tester, FakeBackend backend) async {
  tester.view.physicalSize = const Size(1080, 2400);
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

void main() {
  testWidgets('kartica prikazuje objekat i razloge iznad liste', (
    tester,
  ) async {
    await _pumpHome(tester, _backend());

    expect(find.text(_title), findsOneWidget);
    expect(find.text('Padel klub'), findsOneWidget);
    expect(find.text('Igraš: Padel'), findsOneWidget);
    expect(find.text('U tvom gradu: Mostar'), findsOneWidget);
    expect(
      tester.getBottomLeft(find.byType(RecommendationCard)).dy,
      lessThan(tester.getTopLeft(find.byType(FacilityCard)).dy),
    );
  });

  testWidgets('tap otvara detalje, a povratak osvježi preporuke', (
    tester,
  ) async {
    final backend = _backend(['Padel klub', 'Novi prijedlog']);
    await _pumpHome(tester, backend);

    await tester.tap(find.text('Padel klub'));
    await tester.pumpAndSettle();
    expect(backend.sent('GET', '/facilities/public/7'), hasLength(1));
    expect(backend.sent('GET', _path), hasLength(1));

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Novi prijedlog'), findsOneWidget);
    expect(backend.sent('GET', _path), hasLength(2));
  });

  testWidgets('nova ili otkazana rezervacija osvježi preporuke', (
    tester,
  ) async {
    final backend = _backend(['Padel klub', 'Novi prijedlog']);
    await _pumpHome(tester, backend);

    ProviderScope.containerOf(
      tester.element(find.byType(RecommendationSection)),
    ).read(myReservationsChangesProvider.notifier).notify();
    await tester.pumpAndSettle();

    expect(find.text('Novi prijedlog'), findsOneWidget);
  });

  testWidgets('filter i pretraga sakriju sekciju, a poništavanje je vrati', (
    tester,
  ) async {
    await _pumpHome(tester, _backend());

    await tester.tap(find.widgetWithText(ChoiceChip, 'Tenis'));
    await tester.pumpAndSettle();
    expect(find.text(_title), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Svi sportovi'));
    await tester.pumpAndSettle();
    expect(find.text(_title), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'neretva');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text(_title), findsNothing);
  });

  testWidgets('bez preporuka nema ni naslova', (tester) async {
    await _pumpHome(tester, homeBackend());

    expect(find.text(_title), findsNothing);
    expect(find.text('SC Neretva'), findsOneWidget);
  });

  testWidgets('greška ne sakrije listu, a ponovni pokušaj učita preporuke', (
    tester,
  ) async {
    final backend = _backend();
    final success = backend.responses['GET $_path']!;
    backend.responses['GET $_path'] = (_) =>
        jsonResponse({'message': 'Greška na serveru.'}, 500);
    await _pumpHome(tester, backend);

    expect(find.text('Greška na serveru.'), findsOneWidget);
    expect(find.text('SC Neretva'), findsOneWidget);
    expect(backend.sent('GET', _path), hasLength(1));

    final pending = Completer<http.Response>();
    backend.responses['GET $_path'] = (_) => pending.future;
    final retry = find.widgetWithText(TextButton, 'Pokušaj ponovo');
    await tester.tap(retry);
    await tester.pump();
    expect(tester.widget<TextButton>(retry).onPressed, isNull);

    pending.complete(await success(backend.requests.last));
    await tester.pumpAndSettle();
    expect(find.text('Padel klub'), findsOneWidget);
    expect(find.text('Greška na serveru.'), findsNothing);
  });
}
