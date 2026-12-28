import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';
import 'package:sportreserve_mobile/app.dart';
import 'package:sportreserve_mobile/features/reservations/presentation/my_reservation_card.dart';

import 'support/auth_overrides.dart';
import 'support/fake_backend.dart';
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
    testWidgets(
      'na ${width.toInt()} px lista, detalji i dijalog stanu na ekran',
      (tester) async {
        // Najduži nazivi iz seeda.
        const name = 'Badminton centar Ilidža';
        final backend = myReservationsBackend();
        backend.responses['GET /reservations'] = (_) => jsonResponse(
          pageJson([
            reservationItemJson(
              7,
              facilityName: name,
              courtName: 'Sala za fudbal',
            ),
          ]),
          200,
        );
        backend.responses['GET /reservations/7'] = (_) => jsonResponse(
          reservationJson(
            status: 'Confirmed',
            facilityName: name,
            address: 'Bulevar narodne revolucije 12',
            history: [historyJson('Pending'), historyJson('Confirmed')],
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
        await tester.tap(find.text('Rezervacije'));
        await tester.pumpAndSettle();

        for (final label in ['Sve', 'Predstojeće', 'Završene', 'Otkazane']) {
          final tab = find.widgetWithText(Tab, label);
          final text = find.descendant(of: tab, matching: find.text(label));
          expect(tester.getSize(text).height, lessThan(AppSpacing.xl));
          expect(
            tester.getSize(text).width,
            lessThanOrEqualTo(tester.getSize(tab).width),
          );
          final paragraph = tester.renderObject<RenderParagraph>(
            find.descendant(of: text, matching: find.byType(RichText)),
          );
          expect(
            paragraph.getMaxIntrinsicWidth(double.infinity),
            lessThanOrEqualTo(paragraph.size.width + 0.5),
            reason: '$label je odsječen',
          );
        }
        expect(
          tester.getSize(find.widgetWithText(StatusChip, 'Potvrđena')).height,
          lessThan(AppSpacing.xxl),
        );
        expect(
          tester.getSize(find.textContaining('· 19:00–20:00')).height,
          lessThan(AppSpacing.xl),
        );

        await tester.tap(find.byType(MyReservationCard));
        await tester.pumpAndSettle();
        final cancel = find.widgetWithText(
          OutlinedButton,
          'Otkaži rezervaciju',
        );
        await tester.scrollUntilVisible(
          cancel,
          200,
          scrollable: find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.pumpAndSettle();
        await tester.tap(cancel);
        await tester.pumpAndSettle();
        expect(
          find.widgetWithText(FilledButton, 'Otkaži rezervaciju').hitTestable(),
          findsOneWidget,
        );
        expect(find.text('Bez razloga').hitTestable(), findsOneWidget);
      },
    );
  }
}
