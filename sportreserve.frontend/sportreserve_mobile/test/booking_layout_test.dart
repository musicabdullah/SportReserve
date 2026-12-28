import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';
import 'package:sportreserve_mobile/app.dart';

import 'support/auth_overrides.dart';
import 'support/facility_fixtures.dart';
import 'support/reservation_fixtures.dart';

// Zaseban fajl s pravim fontom, iz istog razloga kao `facilities_layout_test.dart`.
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
    testWidgets('na ${width.toInt()} px termini i potvrda stanu na ekran', (
      tester,
    ) async {
      // Najduži nazivi iz seeda.
      const name = 'Badminton centar Ilidža';
      const address = 'Bulevar narodne revolucije 12';
      final backend = bookingBackend();
      backend.responses['GET /facilities/public/1'] = (_) => jsonResponse(
        facilityDetailsJson(
          name: name,
          address: address,
          courts: [courtJson(101, 'Sala za fudbal', 'Mali fudbal')],
        ),
        200,
      );
      backend.responses['POST /reservations'] = (_) => jsonResponse(
        reservationJson(facilityName: name, address: address),
        201,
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
      await tester.tap(find.text('SC Neretva'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Pogledaj slobodne termine'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pogledaj slobodne termine'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('19:00'));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.textContaining('· 19:00–20:00')).height,
        lessThan(AppSpacing.xl),
      );
      expect(
        tester.getSize(find.text('60,00 KM')).height,
        lessThan(AppSpacing.xxl),
      );

      await tester.tap(find.widgetWithText(FilledButton, 'Nastavi'));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.text('60,00 KM')).height,
        lessThan(AppSpacing.xxl),
      );
      await tester.ensureVisible(find.text('Potvrdi rezervaciju'));
      await tester.pumpAndSettle();
      expect(find.text('Potvrdi rezervaciju').hitTestable(), findsOneWidget);
    });
  }
}
