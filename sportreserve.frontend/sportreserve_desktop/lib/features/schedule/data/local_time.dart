import 'package:material_ui/material_ui.dart';

// Raspored i blokade su u lokalnom vremenu objekta, bez zone: backend `TimeOnly` je "HH:mm:ss",
// a `DateOnly` "yyyy-MM-dd". Ništa se ne konvertuje u UTC.

String _twoDigits(int value) => value.toString().padLeft(2, '0');

TimeOfDay parseTime(String value) {
  final parts = value.split(':');
  return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
}

/// Prikaz vremena: `08:00`.
String formatTime(TimeOfDay time) =>
    '${_twoDigits(time.hour)}:${_twoDigits(time.minute)}';

/// Prikaz raspona: `08:00–10:00`.
String formatTimeRange(TimeOfDay start, TimeOfDay end) =>
    '${formatTime(start)}–${formatTime(end)}';

/// Vrijeme za tijelo zahtjeva: `08:00:00`.
String timeJson(TimeOfDay time) => '${formatTime(time)}:00';

/// Datum bez vremena (lokalna ponoć).
DateTime parseDate(String value) {
  final parsed = DateTime.parse(value);
  return DateTime(parsed.year, parsed.month, parsed.day);
}

/// Datum za tijelo zahtjeva i query parametre: `2026-12-28`.
String dateJson(DateTime date) =>
    '${date.year}-${_twoDigits(date.month)}-${_twoDigits(date.day)}';

/// Današnji datum na računaru, bez vremena.
DateTime today() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

/// Početno vrijeme pickera za kraj: početak (ili 08:00) + [minutes], najkasnije 23:59.
TimeOfDay suggestedEnd(TimeOfDay? start, int minutes) {
  final from = start ?? const TimeOfDay(hour: 8, minute: 0);
  final total = from.hour * 60 + from.minute + minutes;
  final capped = total > 23 * 60 + 59 ? 23 * 60 + 59 : total;
  return TimeOfDay(hour: capped ~/ 60, minute: capped % 60);
}
