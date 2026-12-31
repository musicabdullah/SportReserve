import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';
import 'package:sportreserve_mobile/features/profile/presentation/activity_card.dart';

import 'support/fake_backend.dart';
import 'support/profile_fixtures.dart';

const _path = '/users/me/activity';

Future<void> _openActivity(WidgetTester tester, FakeBackend backend) async {
  useLargeScreen(tester);
  await openProfile(tester, backend);
  await tester.tap(find.text('Historija aktivnosti'));
  await tester.pumpAndSettle();
}

/// Bira današnji dan kao početak i kraj perioda.
Future<void> _pickToday(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.date_range));
  await tester.pumpAndSettle();
  final today = find.text('${DateTime.now().day}').hitTestable().last;
  await tester.tap(today);
  await tester.pump();
  await tester.tap(today);
  await tester.pump();
  await tester.tap(find.byType(TextButton).hitTestable().last);
}

void main() {
  setUpAll(initializeAppFormatting);

  testWidgets('prikazuje događaje, razlog otkazivanja i sažetak', (
    tester,
  ) async {
    await _openActivity(tester, profileBackend());

    expect(find.text('Rezervacija kreirana'), findsOneWidget);
    expect(find.text('Rezervacija otkazana'), findsOneWidget);
    expect(find.text('Termin završen'), findsOneWidget);
    expect(find.text('Razlog: Promjena plana'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('Mali fudbal'), findsOneWidget);
  });

  testWidgets('tap na stavku otvara detalje te rezervacije', (tester) async {
    final backend = profileBackend();
    await _openActivity(tester, backend);
    await tester.tap(find.byType(ActivityCard).first);
    await tester.pumpAndSettle();

    expect(backend.sent('GET', '/reservations/7'), hasLength(1));
    expect(find.text('R-2026-01482'), findsOneWidget);
  });

  testWidgets('period se šalje backendu, a X vraća cijelu historiju', (
    tester,
  ) async {
    final backend = profileBackend();
    await _openActivity(tester, backend);
    backend.responses['GET $_path'] = (_) => activityResponse([]);
    await _pickToday(tester);
    await tester.pumpAndSettle();

    final today = DateTime.now().toIso8601String().substring(0, 10);
    final query = backend.sent('GET', _path).last.url.queryParameters;
    expect(query['dateFrom'], today);
    expect(query['dateTo'], today);
    expect(find.text('Nema aktivnosti u izabranom periodu.'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);

    await tester.tap(find.byTooltip('Prikaži cijelu historiju'));
    await tester.pumpAndSettle();
    expect(
      backend.sent('GET', _path).last.url.queryParameters,
      isNot(contains('dateFrom')),
    );
  });

  testWidgets('kasni odgovor starog perioda ne mijenja sažetak', (
    tester,
  ) async {
    final backend = profileBackend();
    await _openActivity(tester, backend);
    final late = Completer<http.Response>();
    backend.responses['GET $_path'] = (_) => late.future;
    await _pickToday(tester);
    await tester.pump(const Duration(seconds: 1));

    backend.responses['GET $_path'] = (_) =>
        activityResponse([activityJson('Created')], completed: 7);
    await tester.tap(find.byTooltip('Prikaži cijelu historiju'));
    await tester.pumpAndSettle();
    late.complete(activityResponse([], completed: 99));
    await tester.pumpAndSettle();

    expect(find.text('7'), findsOneWidget);
    expect(find.text('99'), findsNothing);
    expect(find.byType(ActivityCard), findsOneWidget);
  });

  testWidgets('bez aktivnosti stoji objašnjenje', (tester) async {
    final backend = profileBackend();
    backend.responses['GET $_path'] = (_) => activityResponse([]);
    await _openActivity(tester, backend);

    expect(find.textContaining('Još nemate aktivnosti.'), findsOneWidget);
  });
}
