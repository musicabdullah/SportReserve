import 'package:intl/intl.dart';

import '../localization/app_localization.dart';

/// Prikaz datuma i vremena. Backend šalje UTC, a korisnik vidi lokalno vrijeme.
class DateFormatter {
  const DateFormatter._();

  static String date(DateTime value) =>
      DateFormat('dd.MM.yyyy.', appLocaleName).format(value.toLocal());

  static String time(DateTime value) =>
      DateFormat('HH:mm', appLocaleName).format(value.toLocal());

  static String dateTime(DateTime value) =>
      DateFormat('dd.MM.yyyy. HH:mm', appLocaleName).format(value.toLocal());

  /// Dan u sedmici: `Četvrtak`.
  static String weekday(DateTime value) => _capitalized('EEEE', value);

  /// Skraćen dan u sedmici: `Čet`.
  static String weekdayShort(DateTime value) => _capitalized('EEE', value);

  /// Mjesec i godina: `Oktobar 2026`.
  static String monthYear(DateTime value) => _capitalized('LLLL yyyy', value);

  /// Skraćen mjesec: `Okt`.
  static String monthShort(DateTime value) => _capitalized('LLL', value);

  // Bosanski nazivi dana i mjeseci u paketu intl počinju malim slovom.
  static String _capitalized(String pattern, DateTime value) {
    final text = DateFormat(pattern, appLocaleName).format(value.toLocal());
    return text[0].toUpperCase() + text.substring(1);
  }
}
