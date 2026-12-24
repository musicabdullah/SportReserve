import '../models/affected_reservation.dart';

/// Greška poziva API-ja s porukom koja se prikazuje korisniku.
///
/// [statusCode] je HTTP status, ili 0 kad server nije dostupan.
/// [fieldErrors] su greške validacije po polju iz backend `ErrorResponse`.
/// [reservations] su aktivne rezervacije zbog kojih je izmjena odbijena (409 blokade), inače prazna lista.
class ApiException implements Exception {
  const ApiException(
    this.statusCode,
    this.message, {
    this.fieldErrors = const {},
    this.reservations = const [],
  });

  final int statusCode;
  final String message;
  final Map<String, List<String>> fieldErrors;
  final List<AffectedReservation> reservations;

  /// Prva greška za polje (ključ u camelCase obliku, kao u backend odgovoru).
  String? fieldError(String field) {
    final errors = fieldErrors[field];
    return errors == null || errors.isEmpty ? null : errors.first;
  }

  @override
  String toString() => 'ApiException($statusCode): $message';
}
