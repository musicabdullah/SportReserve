import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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

    test('poštanski broj je obavezan i ima tačno 5 cifara', () {
      expect(Validators.postalCode(''), 'Poštanski broj je obavezan.');
      expect(Validators.postalCode('88000'), isNull);
      for (final value in ['8800', '880001', '88A00', '88 000']) {
        expect(
          Validators.postalCode(value),
          'Poštanski broj ima tačno 5 cifara.',
        );
      }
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

  // Poruke iz FacilityRequest i CourtUpdateRequest.
  group('objekti i tereni', () {
    test('naziv, adresa i radno vrijeme su obavezni, uz najveću dužinu', () {
      expect(Validators.facilityName(''), 'Naziv je obavezan.');
      expect(Validators.facilityName('a' * 150), isNull);
      expect(
        Validators.facilityName('a' * 151),
        'Naziv može imati najviše 150 znakova.',
      );
      expect(Validators.address('  '), 'Adresa je obavezna.');
      expect(Validators.address('a' * 200), isNull);
      expect(
        Validators.address('a' * 201),
        'Adresa može imati najviše 200 znakova.',
      );
      expect(Validators.workingHours(null), 'Radno vrijeme je obavezno.');
      expect(Validators.workingHours('a' * 100), isNull);
      expect(
        Validators.workingHours('a' * 101),
        'Radno vrijeme može imati najviše 100 znakova.',
      );
    });

    test('opis objekta nije obavezan i ima najviše 1000 znakova', () {
      expect(Validators.facilityDescription(null), isNull);
      expect(Validators.facilityDescription('a' * 1000), isNull);
      expect(
        Validators.facilityDescription('a' * 1001),
        'Opis može imati najviše 1000 znakova.',
      );
    });

    test('kapacitet je cijeli broj od 1 do 500', () {
      expect(Validators.capacity(''), 'Kapacitet je obavezan.');
      for (final value in ['1', '10', '500']) {
        expect(Validators.capacity(value), isNull);
      }
      for (final value in ['0', '501', '-3', 'abc', '2,5']) {
        expect(
          Validators.capacity(value),
          'Kapacitet mora biti između 1 i 500.',
          reason: value,
        );
      }
    });

    test('cijena prihvata zarez ili tačku, od 0 do 1000, s dvije decimale', () {
      expect(Validators.price(''), 'Cijena termina je obavezna.');
      for (final value in ['0', '60', '60,5', '60,50', '45.50', '1000']) {
        expect(Validators.price(value), isNull, reason: value);
      }
      for (final value in ['-1', '1000,01', 'abc', 'NaN', 'Infinity']) {
        expect(
          Validators.price(value),
          'Cijena termina mora biti između 0,00 i 1.000,00 KM.',
          reason: value,
        );
      }
      expect(
        Validators.price('60,505'),
        'Cijena termina može imati najviše 2 decimale.',
      );
    });

    test('parsePrice čita zarez i tačku kao decimalni separator', () {
      expect(Validators.parsePrice('45,50'), 45.5);
      expect(Validators.parsePrice(' 45.50 '), 45.5);
      expect(Validators.parsePrice('x'), isNull);
    });
  });

  // Poruke iz CourtScheduleRequest, CourtBlockRequest i TimeRangeRules.
  group('raspored i blokada', () {
    const eight = TimeOfDay(hour: 8, minute: 0);
    const ten = TimeOfDay(hour: 10, minute: 0);

    test('izbor iz padajuće liste je obavezan', () {
      final court = Validators.requiredSelection<int>('Teren je obavezan.');
      expect(court(null), 'Teren je obavezan.');
      expect(court(5), isNull);
    });

    test('početak i kraj su obavezni', () {
      expect(Validators.startTime(null), 'Vrijeme početka je obavezno.');
      expect(Validators.startTime(eight), isNull);
      expect(
        Validators.endTime(() => eight)(null),
        'Vrijeme kraja je obavezno.',
      );
    });

    test('kraj mora biti poslije početka', () {
      const message = 'Vrijeme početka mora biti prije vremena kraja.';
      expect(Validators.endTime(() => ten)(eight), message);
      expect(Validators.endTime(() => eight)(eight), message);
      expect(Validators.endTime(() => eight)(ten), isNull);
      expect(Validators.endTime(() => null)(ten), isNull);
    });

    test('datum blokade je obavezan, napomena najviše 500 znakova', () {
      expect(Validators.blockDate(null), 'Datum je obavezan.');
      expect(Validators.blockDate(DateTime(2026, 12, 28)), isNull);
      expect(Validators.blockNote(null), isNull);
      expect(Validators.blockNote('a' * 500), isNull);
      expect(
        Validators.blockNote('a' * 501),
        'Napomena može imati najviše 500 znakova.',
      );
    });

    test('kraj perioda ne smije biti prije početka', () {
      final from = DateTime(2026, 12, 28);
      expect(
        Validators.periodEnd(() => from)(DateTime(2026, 12, 27)),
        'Datum "do" ne može biti prije datuma "od".',
      );
      expect(Validators.periodEnd(() => from)(from), isNull);
      expect(Validators.periodEnd(() => null)(DateTime(2026, 12, 27)), isNull);
      expect(Validators.periodEnd(() => from)(null), isNull);
    });
  });
}
