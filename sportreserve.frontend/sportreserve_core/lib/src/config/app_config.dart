/// Konfiguracija aplikacije. Adresa API-ja dolazi isključivo kroz
/// `--dart-define=API_BASE_URL=...` pri pokretanju ili buildu.
class AppConfig {
  const AppConfig._();

  static const String apiBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// Vraća poruku greške ako konfiguracija nije ispravna, inače `null`.
  static String? validate() => validateApiBaseUrl(apiBaseUrl);
}

String? validateApiBaseUrl(String value) {
  if (value.trim().isEmpty) {
    return 'Adresa API-ja nije postavljena. Pokrenite aplikaciju s '
        '--dart-define=API_BASE_URL=<adresa API-ja>.';
  }

  final uri = Uri.tryParse(value);
  final isValid =
      uri != null &&
      uri.isAbsolute &&
      (uri.scheme == 'http' || uri.scheme == 'https') &&
      uri.host.isNotEmpty;
  if (!isValid) {
    return 'Adresa API-ja "$value" nije ispravna. Očekuje se puna adresa '
        'sa shemom http ili https.';
  }

  return null;
}
