import 'package:flutter_test/flutter_test.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

String? _redirect({required bool isLoggedIn, required String location}) =>
    authRedirect(
      isLoggedIn: isLoggedIn,
      location: location,
      publicPaths: const {'/login', '/register', '/forgot-password'},
      loginPath: '/login',
      homePath: '/facilities',
    );

void main() {
  test('neprijavljen na zaštićenoj ruti ide na prijavu', () {
    expect(_redirect(isLoggedIn: false, location: '/facilities'), '/login');
    expect(_redirect(isLoggedIn: false, location: '/profile'), '/login');
  });

  test('neprijavljen ostaje na javnim rutama', () {
    for (final path in ['/login', '/register', '/forgot-password']) {
      expect(_redirect(isLoggedIn: false, location: path), isNull);
    }
  });

  test('prijavljen s javne rute ide na početnu', () {
    for (final path in ['/login', '/register', '/forgot-password']) {
      expect(_redirect(isLoggedIn: true, location: path), '/facilities');
    }
  });

  test('prijavljen ostaje na zaštićenoj ruti', () {
    expect(_redirect(isLoggedIn: true, location: '/reservations'), isNull);
  });
}
