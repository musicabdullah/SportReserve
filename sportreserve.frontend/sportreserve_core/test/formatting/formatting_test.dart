import 'package:flutter_test/flutter_test.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

void main() {
  setUpAll(initializeAppFormatting);

  group('PriceText.format', () {
    test('dvije decimale i decimalni zarez', () {
      expect(PriceText.format(60), '60,00 KM');
      expect(PriceText.format(30.5), '30,50 KM');
    });

    test('hiljade su odvojene tačkom', () {
      expect(PriceText.format(1234.5), '1.234,50 KM');
    });
  });

  group('DateFormatter', () {
    final utc = DateTime.utc(2026, 3, 7, 16, 5);
    final local = utc.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    final expectedDate = '${two(local.day)}.${two(local.month)}.${local.year}.';
    final expectedTime = '${two(local.hour)}:${two(local.minute)}';

    test('datum je u lokalnom vremenu, oblika dd.MM.yyyy.', () {
      expect(DateFormatter.date(utc), expectedDate);
    });

    test('vrijeme je HH:mm u lokalnom vremenu', () {
      expect(DateFormatter.time(utc), expectedTime);
    });

    test('datum i vrijeme zajedno', () {
      expect(DateFormatter.dateTime(utc), '$expectedDate $expectedTime');
    });

    test('dan u sedmici počinje velikim slovom', () {
      final thursday = DateTime(2026, 10, 15);
      expect(DateFormatter.weekday(thursday), 'Četvrtak');
      expect(DateFormatter.weekdayShort(thursday), 'Čet');
    });

    test('mjesec je na bosanskom i počinje velikim slovom', () {
      expect(DateFormatter.monthYear(DateTime(2026, 10, 15)), 'Oktobar 2026');
      expect(DateFormatter.monthShort(DateTime(2026, 10, 15)), 'Okt');
    });
  });
}
