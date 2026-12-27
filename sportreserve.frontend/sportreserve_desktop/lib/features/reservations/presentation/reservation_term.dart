import 'package:sportreserve_core/sportreserve_core.dart';

/// Vrijeme termina u lokalnom vremenu: `19:00–20:00`.
String reservationTime(DateTime startUtc, DateTime endUtc) =>
    '${DateFormatter.time(startUtc)}–${DateFormatter.time(endUtc)}';

/// Termin rezervacije u lokalnom vremenu: `28.12.2026. 19:00–20:00`.
String reservationTerm(DateTime startUtc, DateTime endUtc) =>
    '${DateFormatter.date(startUtc)} ${reservationTime(startUtc, endUtc)}';
