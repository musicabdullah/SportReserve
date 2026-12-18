/// Greška poziva API-ja s porukom koja se prikazuje korisniku.
///
/// [statusCode] je HTTP status, ili 0 kad server nije dostupan.
/// [fieldErrors] su greške validacije po polju iz backend `ErrorResponse`.
class ApiException implements Exception {
  const ApiException(
    this.statusCode,
    this.message, {
    this.fieldErrors = const {},
  });

  final int statusCode;
  final String message;
  final Map<String, List<String>> fieldErrors;

  /// Prva greška za polje (ključ u camelCase obliku, kao u backend odgovoru).
  String? fieldError(String field) {
    final errors = fieldErrors[field];
    return errors == null || errors.isEmpty ? null : errors.first;
  }

  @override
  String toString() => 'ApiException($statusCode): $message';
}
