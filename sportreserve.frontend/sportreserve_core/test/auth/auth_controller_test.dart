import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

class _MemoryStorage implements SessionStorage {
  _MemoryStorage([this.token]);

  StoredToken? token;
  int clears = 0;

  @override
  Future<StoredToken?> read() async => token;

  @override
  Future<void> write(StoredToken value) async => token = value;

  @override
  Future<void> clear() async {
    clears++;
    token = null;
  }
}

const _user = {
  'firstName': 'Amra',
  'lastName': 'Hodžić',
  'username': 'mobile',
  'email': 'mobile@example.com',
  'phone': '061 123 456',
  'cityName': 'Mostar',
  'role': 'Korisnik',
  'cityId': 3,
  'registeredAt': '2026-06-01T10:00:00Z',
  'reservationCount': 24,
  'hasImage': true,
};

StoredToken _validToken([String token = 'sacuvan']) => StoredToken(
  token: token,
  expiresUtc: DateTime.now().toUtc().add(const Duration(hours: 1)),
);

http.Response _json(Object body, int status) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, Object> _authResponse(String token) => {
  'token': token,
  'expiresUtc': DateTime.now()
      .toUtc()
      .add(const Duration(hours: 1))
      .toIso8601String(),
  'user': _user,
};

ProviderContainer _container(
  _MemoryStorage storage,
  MockClientHandler handler,
) {
  final container = ProviderContainer(
    overrides: [
      sessionStorageProvider.overrideWithValue(storage),
      httpClientProvider.overrideWithValue(MockClient(handler)),
      clientAppProvider.overrideWithValue(ClientApp.desktop),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  group('start', () {
    test('bez sačuvanog tokena korisnik nije prijavljen', () async {
      final container = _container(
        _MemoryStorage(),
        (_) async => fail('Bez tokena nema poziva API-ja'),
      );

      expect(await container.read(authControllerProvider.future), isNull);
    });

    test('istekao token se briše bez poziva API-ja', () async {
      final storage = _MemoryStorage(
        StoredToken(
          token: 'star',
          expiresUtc: DateTime.now().toUtc().subtract(
            const Duration(minutes: 1),
          ),
        ),
      );
      final container = _container(
        storage,
        (_) async => fail('Istekao token se ne šalje'),
      );

      expect(await container.read(authControllerProvider.future), isNull);
      expect(storage.token, isNull);
    });

    test('važeći token se provjerava s /users/me i daje profil', () async {
      late http.Request sent;
      final container = _container(_MemoryStorage(_validToken()), (
        request,
      ) async {
        sent = request;
        return _json(_user, 200);
      });

      final session = await container.read(authControllerProvider.future);

      expect(sent.url.path, '/users/me');
      expect(sent.headers['Authorization'], 'Bearer sacuvan');
      expect(session?.user.fullName, 'Amra Hodžić');
    });

    test('opozvan token (401) vodi na prijavu i briše se', () async {
      final storage = _MemoryStorage(_validToken());
      final container = _container(
        storage,
        (_) async => http.Response('', 401),
      );

      expect(await container.read(authControllerProvider.future), isNull);
      expect(storage.token, isNull);
      expect(container.read(currentTokenProvider).value, isNull);
    });

    test(
      'nedostupan server daje grešku, a token ostaje za ponovni pokušaj',
      () async {
        final storage = _MemoryStorage(_validToken());
        final container = _container(
          storage,
          (_) async => throw http.ClientException('Connection refused'),
        );

        await expectLater(
          container.read(authControllerProvider.future),
          throwsA(isA<ApiException>()),
        );
        expect(container.read(authControllerProvider).hasError, isTrue);
        expect(storage.token, isNotNull);
      },
    );
  });

  group('prijava', () {
    test(
      'šalje aplikaciju, čuva token i šalje ga uz sljedeće zahtjeve',
      () async {
        final storage = _MemoryStorage();
        final sent = <http.Request>[];
        final container = _container(storage, (request) async {
          sent.add(request);
          return request.url.path == '/auth/login'
              ? _json(_authResponse('novi'), 200)
              : _json(_user, 200);
        });
        await container.read(authControllerProvider.future);

        await container
            .read(authControllerProvider.notifier)
            .login(usernameOrEmail: 'desktop', password: 'test');
        await container.read(apiClientProvider).get('/users/me');

        expect(jsonDecode(sent.first.body), {
          'usernameOrEmail': 'desktop',
          'password': 'test',
          'clientApp': 'Desktop',
        });
        expect(sent.first.headers.containsKey('Authorization'), isFalse);
        expect(sent.last.headers['Authorization'], 'Bearer novi');
        expect(storage.token?.token, 'novi');
        expect(
          container.read(authControllerProvider).value?.user.username,
          'mobile',
        );
      },
    );

    test('odbijena prijava baca poruku backenda i ne mijenja stanje', () async {
      final container = _container(
        _MemoryStorage(),
        (_) async => _json({
          'message': 'Desktop aplikaciju mogu koristiti samo administratori.',
        }, 403),
      );
      await container.read(authControllerProvider.future);

      await expectLater(
        container
            .read(authControllerProvider.notifier)
            .login(usernameOrEmail: 'mobile', password: 'test'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'Desktop aplikaciju mogu koristiti samo administratori.',
          ),
        ),
      );
      expect(container.read(authControllerProvider).value, isNull);
    });
  });

  group('updateUser', () {
    final updated = UserProfile.fromJson({..._user, 'firstName': 'Emina'});

    test('mijenja profil i zadržava token', () async {
      final container = _container(
        _MemoryStorage(_validToken()),
        (_) async => _json(_user, 200),
      );
      await container.read(authControllerProvider.future);

      container.read(authControllerProvider.notifier).updateUser(updated);

      final session = container.read(authControllerProvider).value;
      expect(session?.user.firstName, 'Emina');
      expect(session?.token.token, 'sacuvan');
    });

    test(
      'odbacuje kasni odgovor poslije odjave i za drugog korisnika',
      () async {
        final container = _container(
          _MemoryStorage(_validToken()),
          (_) async => _json({..._user, 'username': 'drugi'}, 200),
        );
        await container.read(authControllerProvider.future);
        final controller = container.read(authControllerProvider.notifier);

        controller.updateUser(updated);
        expect(
          container.read(authControllerProvider).value?.user.username,
          'drugi',
        );

        await controller.expire();
        controller.updateUser(updated);
        expect(container.read(authControllerProvider).value, isNull);
      },
    );
  });

  group('odjava', () {
    test('opoziva token na serveru i briše sesiju', () async {
      final storage = _MemoryStorage(_validToken());
      final sent = <http.Request>[];
      final container = _container(storage, (request) async {
        sent.add(request);
        return request.url.path == '/users/me'
            ? _json(_user, 200)
            : http.Response('', 204);
      });
      await container.read(authControllerProvider.future);

      await container.read(authControllerProvider.notifier).logout();

      expect(sent.last.url.path, '/auth/logout');
      expect(sent.last.headers['Authorization'], 'Bearer sacuvan');
      expect(container.read(authControllerProvider).value, isNull);
      expect(storage.token, isNull);
    });

    test('briše lokalnu sesiju i kad server ne odgovori', () async {
      final storage = _MemoryStorage(_validToken());
      final container = _container(storage, (request) async {
        if (request.url.path == '/users/me') return _json(_user, 200);
        throw http.ClientException('Connection refused');
      });
      await container.read(authControllerProvider.future);

      await container.read(authControllerProvider.notifier).logout();

      expect(container.read(authControllerProvider).value, isNull);
      expect(storage.token, isNull);
    });

    test(
      '401 na zahtjevu s tokenom odjavljuje jednom, i kad ih stigne više',
      () async {
        final storage = _MemoryStorage(_validToken());
        var meCalls = 0;
        final container = _container(storage, (request) async {
          if (request.url.path == '/users/me' && meCalls++ == 0) {
            return _json(_user, 200);
          }
          return http.Response('', 401);
        });
        await container.read(authControllerProvider.future);
        final api = container.read(apiClientProvider);

        final results = await Future.wait([
          api
              .get('/reservations')
              .then<Object?>((v) => v, onError: (Object e) => e),
          api
              .get('/users/me')
              .then<Object?>((v) => v, onError: (Object e) => e),
        ]);

        expect(results, everyElement(isA<ApiException>()));
        expect(container.read(authControllerProvider).value, isNull);
        expect(storage.clears, 1);
      },
    );
  });
}
