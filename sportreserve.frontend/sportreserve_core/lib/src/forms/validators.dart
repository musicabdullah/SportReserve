import 'package:material_ui/material_ui.dart';

/// Validacija polja s istim pravilima i porukama kao backend (`SportReserve.Model`),
/// da korisnik vidi grešku prije slanja i da se poruka ne mijenja poslije odgovora servera.
///
/// Redoslijed je kao kod backenda: obavezno, dužina, format.
abstract final class Validators {
  // AccountRules.EmailPattern / PasswordPattern
  static final RegExp _email = RegExp(r'^[^@\s]+@[^@\s.]+(?:\.[^@\s.]+)+$');
  static final RegExp _password = RegExp(
    r'^(?=.*\p{L})(?=.*[0-9]).{8,100}$',
    unicode: true,
  );
  // RegisterRequest.Username / Phone, PasswordResetRules.CodePattern
  static final RegExp _username = RegExp(r'^[A-Za-z0-9._-]{3,50}$');
  static final RegExp _phone = RegExp(r'^\+?[0-9](?: ?[0-9]){7,14}$');
  static final RegExp _code = RegExp(r'^[0-9]{6}$');

  static const String emailFormatMessage =
      'Email mora biti u formatu ime@domena.ba.';
  static const String passwordFormatMessage =
      'Lozinka mora imati 8 do 100 znakova, bar jedno slovo i bar jedan broj.';

  /// Prijava namjerno ne provjerava format, kao `LoginRequest`.
  static String? loginIdentifier(String? value) => _check(
    value,
    required: 'Email ili korisničko ime je obavezno.',
    maxLength: 256,
    tooLong: 'Email ili korisničko ime može imati najviše 256 znakova.',
  );

  static String? loginPassword(String? value) => _check(
    value,
    required: 'Lozinka je obavezna.',
    maxLength: 100,
    tooLong: 'Lozinka može imati najviše 100 znakova.',
  );

  static String? firstName(String? value) => _check(
    value,
    required: 'Ime je obavezno.',
    maxLength: 50,
    tooLong: 'Ime može imati najviše 50 znakova.',
  );

  static String? lastName(String? value) => _check(
    value,
    required: 'Prezime je obavezno.',
    maxLength: 50,
    tooLong: 'Prezime može imati najviše 50 znakova.',
  );

  static String? username(String? value) => _check(
    value,
    required: 'Korisničko ime je obavezno.',
    pattern: _username,
    invalid:
        'Korisničko ime mora imati 3 do 50 znakova: slova (a–z), brojevi, '
        'tačka, crtica ili donja crta.',
  );

  static String? email(String? value) => _check(
    value,
    required: 'Email je obavezan.',
    maxLength: 256,
    tooLong: 'Email može imati najviše 256 znakova.',
    pattern: _email,
    invalid: emailFormatMessage,
  );

  static String? phone(String? value) => _check(
    value,
    required: 'Telefon je obavezan.',
    maxLength: 20,
    tooLong: 'Telefon može imati najviše 20 znakova.',
    pattern: _phone,
    invalid: 'Telefon mora imati 8 do 15 cifara, npr. 061 123 456 ili +387 61 123 456.',
  );

  static String? password(String? value) => _check(
    value,
    required: 'Lozinka je obavezna.',
    pattern: _password,
    invalid: passwordFormatMessage,
  );

  static String? newPassword(String? value) => _check(
    value,
    required: 'Nova lozinka je obavezna.',
    pattern: _password,
    invalid: passwordFormatMessage,
  );

  static String? code(String? value) => _check(
    value,
    required: 'Kod je obavezan.',
    pattern: _code,
    invalid: 'Kod ima tačno 6 cifara.',
  );

  // ReferenceRequest.Name, CityRequest.PostalCode, SportRequest/ReservationStatusRequest.Description
  static String? referenceName(String? value) => _check(
    value,
    required: 'Naziv je obavezan.',
    maxLength: 100,
    tooLong: 'Naziv može imati najviše 100 znakova.',
  );

  static String? postalCode(String? value) => _check(
    value,
    required: 'Poštanski broj je obavezan.',
    maxLength: 10,
    tooLong: 'Poštanski broj može imati najviše 10 znakova.',
  );

  /// Opis nije obavezan, pa se provjerava samo dužina.
  static String? description(String? value) =>
      value != null && value.length > 500
      ? 'Opis može imati najviše 500 znakova.'
      : null;

  /// Potvrda se poredi s trenutnom vrijednošću lozinke u trenutku validacije.
  static FormFieldValidator<String> confirmPassword(
    String Function() password,
  ) =>
      (value) =>
          _check(value, required: 'Potvrda lozinke je obavezna.') ??
          (value == password() ? null : 'Lozinke se ne podudaraju.');

  // [Required] na backendu odbija i prazan string i string od samih razmaka.
  static String? _check(
    String? value, {
    required String required,
    int? maxLength,
    String? tooLong,
    RegExp? pattern,
    String? invalid,
  }) {
    if (value == null || value.trim().isEmpty) return required;
    if (maxLength != null && value.length > maxLength) return tooLong;
    if (pattern != null && !pattern.hasMatch(value)) return invalid;
    return null;
  }
}
