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
  // CityRequest.PostalCode
  static final RegExp _postalCode = RegExp(r'^[0-9]{5}$');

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

  // ChangePasswordRequest.CurrentPassword: format se ne provjerava, kao ni pri prijavi.
  static String? currentPassword(String? value) => _check(
    value,
    required: 'Trenutna lozinka je obavezna.',
    maxLength: 100,
    tooLong: 'Trenutna lozinka može imati najviše 100 znakova.',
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
    pattern: _postalCode,
    invalid: 'Poštanski broj ima tačno 5 cifara.',
  );

  /// Opis nije obavezan, pa se provjerava samo dužina.
  static String? description(String? value) =>
      value != null && value.length > 500
      ? 'Opis može imati najviše 500 znakova.'
      : null;

  // FacilityRequest
  static String? facilityName(String? value) => _check(
    value,
    required: 'Naziv je obavezan.',
    maxLength: 150,
    tooLong: 'Naziv može imati najviše 150 znakova.',
  );

  static String? address(String? value) => _check(
    value,
    required: 'Adresa je obavezna.',
    maxLength: 200,
    tooLong: 'Adresa može imati najviše 200 znakova.',
  );

  static String? workingHours(String? value) => _check(
    value,
    required: 'Radno vrijeme je obavezno.',
    maxLength: 100,
    tooLong: 'Radno vrijeme može imati najviše 100 znakova.',
  );

  /// Opis objekta nije obavezan, pa se provjerava samo dužina.
  static String? facilityDescription(String? value) =>
      value != null && value.length > 1000
      ? 'Opis može imati najviše 1000 znakova.'
      : null;

  // CourtUpdateRequest.Capacity / Price
  static String? capacity(String? value) {
    final required = _check(value, required: 'Kapacitet je obavezan.');
    if (required != null) return required;
    final number = int.tryParse(value!.trim());
    return number == null || number < 1 || number > 500
        ? 'Kapacitet mora biti između 1 i 500.'
        : null;
  }

  static String? price(String? value) {
    final required = _check(value, required: 'Cijena termina je obavezna.');
    if (required != null) return required;
    final number = parsePrice(value!);
    if (number == null || number.isNaN || number < 0 || number > 1000) {
      return 'Cijena termina mora biti između 0,00 i 1.000,00 KM.';
    }
    // Kolona je decimal(10,2), kao provjera u CourtUpdateRequest.Validate.
    return (number * 100).round() / 100 != number
        ? 'Cijena termina može imati najviše 2 decimale.'
        : null;
  }

  /// Obavezan izbor iz padajuće liste; [message] je poruka backenda za to polje
  /// (npr. "Teren je obavezan.").
  static FormFieldValidator<T> requiredSelection<T>(String message) =>
      (value) => value == null ? message : null;

  // CourtScheduleRequest / CourtBlockRequest (TimeRangeRules)
  static String? startTime(TimeOfDay? value) =>
      value == null ? 'Vrijeme početka je obavezno.' : null;

  /// Kraj se poredi s početkom u trenutku validacije.
  static FormFieldValidator<TimeOfDay> endTime(TimeOfDay? Function() start) =>
      (value) {
        if (value == null) return 'Vrijeme kraja je obavezno.';
        final from = start();
        return from != null &&
                from.hour * 60 + from.minute >= value.hour * 60 + value.minute
            ? 'Vrijeme početka mora biti prije vremena kraja.'
            : null;
      };

  // CourtBlockRequest.Date / Note
  static String? blockDate(DateTime? value) =>
      value == null ? 'Datum je obavezan.' : null;

  /// Napomena nije obavezna, pa se provjerava samo dužina.
  static String? blockNote(String? value) => value != null && value.length > 500
      ? 'Napomena može imati najviše 500 znakova.'
      : null;

  // ReservationStatusChangeRequest.Note: ista granica i poruka kao napomena blokade.
  static String? statusNote(String? value) => blockNote(value);

  /// Kraj perioda filtera ne smije biti prije početka.
  static FormFieldValidator<DateTime> periodEnd(DateTime? Function() from) =>
      (value) {
        final start = from();
        return value != null && start != null && value.isBefore(start)
            ? 'Datum "do" ne može biti prije datuma "od".'
            : null;
      };

  /// Cijena iz polja: decimalni separator može biti zarez ili tačka ("45,50" i "45.50").
  static num? parsePrice(String value) =>
      num.tryParse(value.trim().replaceAll(',', '.'));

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
