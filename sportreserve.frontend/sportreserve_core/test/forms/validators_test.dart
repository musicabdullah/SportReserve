import 'package:flutter_test/flutter_test.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

// Poruke su doslovno iz SportReserve.Model (RegisterRequest, LoginRequest,
// ResetPasswordRequest, AccountRules, PasswordResetRules).
void main() {
  group('obavezno polje', () {
    test('prazno i samo razmaci su greška, kao [Required] na backendu', () {
      for (final value in [null, '', '   ']) {
        expect(Validators.email(value), 'Email je obavezan.');
        expect(
          Validators.loginIdentifier(value),
          'Email ili korisničko ime je obavezno.',
        );
        expect(Validators.newPassword(value), 'Nova lozinka je obavezna.');
        expect(Validators.code(value), 'Kod je obavezan.');
      }
    });
  });

  group('email', () {
    test('prihvata ime@domena.ba', () {
      expect(Validators.email('mobile@example.com'), isNull);
      expect(Validators.email('ime.prezime@mail.co.ba'), isNull);
    });

    test('odbija adresu bez domene, bez tačke ili s razmakom', () {
      for (final value in ['mobile', 'mobile@', 'a@b', 'a b@c.ba', 'a@b.']) {
        expect(Validators.email(value), Validators.emailFormatMessage);
      }
    });

    test('najviše 256 znakova', () {
      final local = 'a' * 248; // + '@mail.ba' = 256
      expect(Validators.email('$local@mail.ba'), isNull);
      expect(
        Validators.email('${local}x@mail.ba'),
        'Email može imati najviše 256 znakova.',
      );
    });
  });

  group('lozinka', () {
    test('8 do 100 znakova, bar jedno slovo i bar jedan broj', () {
      expect(Validators.password('lozinka1'), isNull);
      expect(
        Validators.password('čćžšđ123'),
        isNull,
        reason: 'naša slova su slova (\\p{L})',
      );
      for (final value in [
        'lozink1',
        'lozinkaaa',
        '12345678',
        'a1${'x' * 99}',
      ]) {
        expect(Validators.password(value), Validators.passwordFormatMessage);
      }
      expect(Validators.password('a1${'x' * 98}'), isNull);
    });

    test('potvrda mora biti ista kao lozinka', () {
      final validator = Validators.confirmPassword(() => 'lozinka1');
      expect(validator(''), 'Potvrda lozinke je obavezna.');
      expect(validator('lozinka2'), 'Lozinke se ne podudaraju.');
      expect(validator('lozinka1'), isNull);
    });

    test('prijava ne provjerava format, samo dužinu', () {
      expect(Validators.loginPassword('test'), isNull);
      expect(
        Validators.loginPassword('x' * 101),
        'Lozinka može imati najviše 100 znakova.',
      );
    });
  });

  test('korisničko ime: 3 do 50 znakova, bez @', () {
    const message =
        'Korisničko ime mora imati 3 do 50 znakova: slova (a–z), '
        'brojevi, tačka, crtica ili donja crta.';
    expect(Validators.username('abc'), isNull);
    expect(Validators.username('ime.prezime_1-2'), isNull);
    expect(Validators.username('x' * 50), isNull);
    for (final value in ['ab', 'x' * 51, 'ime@mail', 'ime prezime', 'čamil']) {
      expect(Validators.username(value), message);
    }
  });

  test('telefon: 8 do 15 cifara, razmaci i + dozvoljeni', () {
    const message =
        'Telefon mora imati 8 do 15 cifara, npr. 061 123 456 ili +387 61 123 456.';
    expect(Validators.phone('061 123 456'), isNull);
    expect(Validators.phone('+387 61 123 456'), isNull);
    expect(Validators.phone('12345678'), isNull);
    expect(Validators.phone('1' * 15), isNull);
    for (final value in ['1234567', '1' * 16, '061-123-456', '061  123456']) {
      expect(Validators.phone(value), message);
    }
    expect(
      Validators.phone('+387 61 123 456 78 90'),
      'Telefon može imati najviše 20 znakova.',
    );
  });

  test('ime i prezime: najviše 50 znakova', () {
    expect(Validators.firstName('Amra'), isNull);
    expect(
      Validators.firstName('x' * 51),
      'Ime može imati najviše 50 znakova.',
    );
    expect(
      Validators.lastName('x' * 51),
      'Prezime može imati najviše 50 znakova.',
    );
  });

  test('kod: tačno 6 cifara', () {
    expect(Validators.code('123456'), isNull);
    for (final value in ['12345', '1234567', '12a456']) {
      expect(Validators.code(value), 'Kod ima tačno 6 cifara.');
    }
  });

  // ReferenceRequest, CityRequest, SportRequest.
  group('šifarnici', () {
    test('naziv je obavezan i ima najviše 100 znakova', () {
      for (final value in [null, '', '   ']) {
        expect(Validators.referenceName(value), 'Naziv je obavezan.');
      }
      expect(Validators.referenceName('a' * 100), isNull);
      expect(
        Validators.referenceName('a' * 101),
        'Naziv može imati najviše 100 znakova.',
      );
    });

    test('poštanski broj je obavezan i ima najviše 10 znakova', () {
      expect(Validators.postalCode(''), 'Poštanski broj je obavezan.');
      expect(Validators.postalCode('88000'), isNull);
      expect(Validators.postalCode('1' * 10), isNull);
      expect(
        Validators.postalCode('1' * 11),
        'Poštanski broj može imati najviše 10 znakova.',
      );
    });

    test('opis nije obavezan i ima najviše 500 znakova', () {
      expect(Validators.description(null), isNull);
      expect(Validators.description(''), isNull);
      expect(Validators.description('a' * 500), isNull);
      expect(
        Validators.description('a' * 501),
        'Opis može imati najviše 500 znakova.',
      );
    });
  });
}
