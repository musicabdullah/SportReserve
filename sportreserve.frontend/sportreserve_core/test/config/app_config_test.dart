import 'package:flutter_test/flutter_test.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

void main() {
  group('validateApiBaseUrl', () {
    test('prazna vrijednost traži --dart-define', () {
      expect(validateApiBaseUrl(''), contains('--dart-define=API_BASE_URL'));
      expect(validateApiBaseUrl('   '), contains('--dart-define=API_BASE_URL'));
    });

    test('adresa bez sheme nije ispravna', () {
      expect(validateApiBaseUrl('localhost:5080'), contains('nije ispravna'));
    });

    test('shema koja nije http ili https nije ispravna', () {
      expect(
        validateApiBaseUrl('ftp://localhost:5080'),
        contains('nije ispravna'),
      );
    });

    test('ispravne adrese prolaze', () {
      expect(validateApiBaseUrl('http://localhost:5080'), isNull);
      expect(validateApiBaseUrl('http://10.0.2.2:5080/'), isNull);
      expect(validateApiBaseUrl('https://api.example.com'), isNull);
    });
  });
}
