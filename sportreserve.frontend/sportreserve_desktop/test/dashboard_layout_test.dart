import 'dart:io';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';
import 'package:sportreserve_desktop/features/dashboard/presentation/dashboard_page.dart';
import 'package:sportreserve_desktop/features/dashboard/presentation/recent_reservations.dart';
import 'package:sportreserve_desktop/features/schedule/data/local_time.dart';

import 'support/auth_overrides.dart';
import 'support/dashboard_fixtures.dart';
import 'support/facility_fixtures.dart';
import 'support/fake_backend.dart';
import 'support/reservation_fixtures.dart';

// Zaseban fajl: pravi font se učita za cijeli proces testa, a testni ima previše široke znakove
// da bi se provjerilo šta stvarno stane u prozor.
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

  // Prozor aplikacije se otvara na 1440 px; 1366 px je čest laptop.
  for (final windowWidth in [1366.0, 1440.0, 1920.0]) {
    for (final dayCount in [1, 31, 366]) {
      testWidgets('na ${windowWidth.toInt()} px period od $dayCount dana i '
          'status stanu, a oznake dana se ne preklapaju', (tester) async {
        final first = DateTime(2026);
        final backend = FakeBackend();
        backend.responses['GET /admin/dashboard'] = (_) => jsonResponse({
          ...dashboardJson(),
          'reservationsByDay': [
            for (var i = 0; i < dayCount; i++)
              {
                'date': dateJson(DateTime(first.year, first.month, 1 + i)),
                'count': 1 + i % 9,
              },
          ],
          // Najduži nazivi iz seeda.
          'recentReservations': [
            {
              ...reservationJson(7, start: DateTime.utc(2026, 12, 28, 18)),
              'sportsFacilityName': 'Badminton centar Ilidža',
              'courtName': 'Badminton sala',
              'userFullName': 'Aleksandra Hadžiahmetović',
            },
          ],
        }, 200);

        await pumpDesktopPage(
          tester,
          backend,
          const DashboardPage(),
          size: Size(windowWidth - AppSpacing.sidebarWidth, 1100),
        );

        expect(
          tester.getRect(find.text('Potvrđena')).right,
          lessThan(tester.getRect(find.byType(RecentReservations)).right),
        );
        final labels =
            tester
                .widgetList<Text>(
                  find.descendant(
                    of: find.byType(BarChart),
                    matching: find.byType(Text),
                  ),
                )
                .where((text) => text.data!.endsWith('.'))
                .map((text) => tester.getRect(find.byWidget(text)))
                .toList()
              ..sort((a, b) => a.left.compareTo(b.left));
        expect(labels, isNotEmpty);
        for (var i = 1; i < labels.length; i++) {
          expect(labels[i].left, greaterThan(labels[i - 1].right));
        }
      });
    }
  }
}
