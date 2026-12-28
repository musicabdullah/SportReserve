import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import 'support/auth_overrides.dart';
import 'support/profile_fixtures.dart';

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
      'na ${width.toInt()} px profil, forme i historija stanu na ekran',
      (tester) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final backend = profileBackend();
        backend.responses['GET /users/me'] = (_) => jsonResponse({
          ...userJson,
          'email': 'amra.hodzic-mehmedovic@example.com',
        }, 200);
        backend.responses['GET /users/me/activity'] = (_) => activityResponse(
          [
            activityJson(
              'Cancelled',
              reason: 'Rezervacija nije potvrđena na vrijeme',
              facilityName: 'Badminton centar Ilidža',
              courtName: 'Sala za fudbal',
            ),
          ],
          cancelled: 1,
          topSport: 'Stoni tenis',
        );
        await openProfile(tester, backend);

        for (final action in [
          'Izmijeni podatke',
          'Promijeni lozinku',
          'Historija aktivnosti',
        ]) {
          await tester.scrollUntilVisible(
            find.text(action),
            200,
            scrollable: find
                .descendant(
                  of: find.byType(ListView),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text(action));
          await tester.pumpAndSettle();
          expect(find.byType(BackButton), findsOneWidget);
          if (action == 'Historija aktivnosti') {
            await tester.tap(find.byIcon(Icons.date_range));
            await tester.pumpAndSettle();
            await tester.tap(find.byIcon(Icons.close).last);
            await tester.pumpAndSettle();
          }
          await tester.tap(find.byType(BackButton));
          await tester.pumpAndSettle();
        }
      },
    );
  }
}
