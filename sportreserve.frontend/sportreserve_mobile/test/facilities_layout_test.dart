import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportreserve_core/sportreserve_core.dart';
import 'package:sportreserve_mobile/app.dart';
import 'package:sportreserve_mobile/features/facilities/presentation/recommendation_section.dart';

import 'support/auth_overrides.dart';
import 'support/facility_fixtures.dart';
import 'support/fake_backend.dart';

// Zaseban fajl: pravi font se učita za cijeli proces testa, a testni ima previše široke znakove
// da bi se provjerilo šta stvarno stane na telefon.
void main() {
  setUpAll(() async {
    await initializeAppFormatting();
    // Veličina slova u imenima fajlova zavisi od Flutter keša, a Linux (CI) je razlikuje.
    const weights = {
      'roboto-regular.ttf',
      'roboto-medium.ttf',
      'roboto-bold.ttf',
    };
    final files =
        Directory(
          '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts',
        ).listSync().whereType<File>().where(
          (file) => weights.contains(file.uri.pathSegments.last.toLowerCase()),
        );
    expect(files, hasLength(weights.length));
    final roboto = FontLoader('Roboto');
    for (final file in files) {
      roboto.addFont(
        Future.value(ByteData.sublistView(file.readAsBytesSync())),
      );
    }
    await roboto.load();
  });

  for (final width in [360.0, 411.0]) {
    testWidgets('na ${width.toInt()} px najduži nazivi stanu na oba ekrana', (
      tester,
    ) async {
      // Najduži nazivi iz seeda.
      const name = 'Badminton centar Ilidža';
      const address = 'Bulevar narodne revolucije 12';
      final backend = homeBackend();
      backend.responses['GET /facilities/public'] = (_) => jsonResponse(
        pageJson([
          facilityJson(
            1,
            name,
            address: address,
            sports: ['Badminton', 'Mali fudbal', 'Rukomet'],
          ),
        ]),
        200,
      );
      backend.responses['GET /facilities/public/1'] = (_) => jsonResponse(
        facilityDetailsJson(
          name: name,
          address: address,
          workingHours: '09:00 – 22:00, nedjeljom zatvoreno',
          courts: [courtJson(101, 'Sala za fudbal', 'Mali fudbal')],
        ),
        200,
      );
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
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

      // Prekoračenje bi samo oborilo test; ovdje se provjerava da se cijena ne prelama.
      final price = tester.getRect(find.text('od 30,00 KM / termin'));
      expect(price.height, lessThan(AppSpacing.xl));
      expect(
        price.center.dy,
        closeTo(tester.getCenter(find.text('3 terena')).dy, 1),
      );

      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.text('60,00 KM')).height,
        lessThan(AppSpacing.xxl),
      );
      expect(find.text('Pogledaj slobodne termine'), findsOneWidget);
    });

    testWidgets('na ${width.toInt()} px preporuke stanu i uz uvećan tekst', (
      tester,
    ) async {
      final backend = homeBackend();
      backend.responses['GET /recommendations'] = (_) => jsonResponse([
        recommendationJson(7, 'Badminton centar Ilidža', [
          'Tvoje rezervacije u gradu: Banja Luka',
          'Rezervacija u zadnjih 30 dana: 11',
        ]),
        recommendationJson(8, 'SC Una', ['Nedavno pregledano']),
      ], 200);
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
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

      // Prekoračenje bi samo oborilo test; kartice su iste visine, a druga viri iz ekrana.
      final cards = find.byType(RecommendationCard);
      expect(
        tester.getSize(cards.first).height,
        tester.getSize(cards.last).height,
      );
      expect(tester.getTopLeft(cards.last).dx, lessThan(width));
    });
  }
}
