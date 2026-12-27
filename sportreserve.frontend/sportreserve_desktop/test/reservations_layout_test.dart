import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportreserve_core/sportreserve_core.dart';
import 'package:sportreserve_desktop/features/reservations/presentation/reservation_list_page.dart';
import 'package:sportreserve_desktop/widgets/paged_data_table.dart';

import 'support/auth_overrides.dart';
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
    testWidgets('na ${windowWidth.toInt()} px datumi su u jednom redu, a '
        'status se vidi pored panela', (tester) async {
      final backend = FakeBackend();
      backend.responses['GET /facilities'] = (_) =>
          jsonResponse(pageJson(const []), 200);
      backend.responses['GET /reservation-statuses'] = (_) =>
          jsonResponse(pageJson(statusesJson()), 200);
      backend.responses['GET /cancellation-reasons'] = (_) =>
          jsonResponse(pageJson(const []), 200);
      // Najduži nazivi iz seeda.
      backend.responses['GET /admin/reservations'] = (_) => jsonResponse(
        pageJson([
          {
            ...reservationJson(7, start: DateTime.utc(2026, 12, 28, 18)),
            'sportsFacilityName': 'Badminton centar Ilidža',
            'courtName': 'Badminton sala',
            'userFullName': 'Selma Hadžić',
          },
        ]),
        200,
      );
      await pumpDesktopPage(
        tester,
        backend,
        ReservationListPage.fromQuery(const {'date': '2026-12-05'}),
        size: Size(windowWidth - AppSpacing.sidebarWidth, 900),
      );

      final dates = find.text('05.12.2026.');
      expect(dates, findsNWidgets(2));
      for (final date in dates.evaluate()) {
        expect(date.size!.height, lessThan(AppSpacing.xxl));
      }
      expect(
        tester.getRect(find.text('Potvrđena')).right,
        lessThan(
          tester.getRect(find.byType(PagedDataTable<Reservation>)).right,
        ),
      );
    });
  }
}
