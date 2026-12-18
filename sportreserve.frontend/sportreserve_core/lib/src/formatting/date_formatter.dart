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
}
