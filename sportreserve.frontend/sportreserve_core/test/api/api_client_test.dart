import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

const _baseUrl = 'http://localhost:5080';

ApiClient _client(
  MockClientHandler handler, {
  String? token,
  void Function()? onUnauthorized,
}) => ApiClient(
  _baseUrl,
  client: MockClient(handler),
  tokenProvider: () => token,
  onUnauthorized: onUnauthorized,
);

http.Response _json(Object body, int status) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  group('buildUri', () {
    test('spaja adresu i putanju s tačno jednom kosom crtom', () {
      for (final base in [_baseUrl, '$_baseUrl/']) {
        final client = ApiClient(base);
        expect(
          client.buildUri('/api/cities').toString(),
          '$_baseUrl/api/cities',
        );
        expect(
          client.buildUri('api/cities').toString(),
          '$_baseUrl/api/cities',
        );
      }
    });

    test('dodaje query parametre', () {
      final uri = ApiClient(_baseUrl)
          .buildUri('/api/cities', query: {'page': '2', 'name': 'Mostar'});
      expect(uri.queryParameters, {'page': '2', 'name': 'Mostar'});
    });
  });

  test('2xx vraća dekodiran JSON i šalje tijelo kao JSON', () async {
    late http.Request sent;
    final client = _client((request) async {
      sent = request;
      return _json({'id': 1, 'name': 'Mostar'}, 201);
    });

    final result = await client.post('/api/cities', body: {'name': 'Mostar'});

    expect(result, {'id': 1, 'name': 'Mostar'});
    expect(sent.method, 'POST');
    expect(sent.headers['Content-Type'], startsWith('application/json'));
    expect(jsonDecode(sent.body), {'name': 'Mostar'});
  });

  test('2xx s tijelom koje nije JSON daje generičku poruku', () async {
    final client = _client((_) async => http.Response('<html>OK</html>', 200));

    final error = await _capture(client.get('/api/cities'));

    expect(error.statusCode, 200);
    expect(error.message, ApiClient.unexpectedErrorMessage);
  });

  test('204 bez tijela vraća null', () async {
    final client = _client((_) async => http.Response('', 204));
    expect(await client.delete('/api/cities/1'), isNull);
  });

  test('400 prenosi poruku i greške po polju iz ErrorResponse', () async {
    final client = _client(
      (_) async => _json({
        'message': 'Podaci nisu ispravni.',
        'errors': {
          'name': ['Naziv je obavezan.'],
        },
      }, 400),
    );

    final error = await _capture(client.get('/api/cities'));

    expect(error.statusCode, 400);
    expect(error.message, 'Podaci nisu ispravni.');
    expect(error.fieldError('name'), 'Naziv je obavezan.');
    expect(error.fieldError('city'), isNull);
  });

  test('409 prenosi poruku backenda', () async {
    final client = _client(
      (_) async => _json({'message': 'Termin je upravo zauzet.'}, 409),
    );

    final error = await _capture(client.post('/api/reservations'));

    expect(error.statusCode, 409);
    expect(error.message, 'Termin je upravo zauzet.');
    expect(error.fieldErrors, isEmpty);
  });

  test(
    'šalje token kao Bearer kad postoji, a bez tokena nema zaglavlja',
    () async {
      final sent = <http.Request>[];
      Future<http.Response> handler(http.Request request) async {
        sent.add(request);
        return http.Response('', 204);
      }

      await _client(handler, token: 'abc').get('/users/me');
      await _client(handler).get('/users/me');
      await _client(handler, token: '').get('/users/me');

      expect(sent[0].headers['Authorization'], 'Bearer abc');
      expect(sent[1].headers.containsKey('Authorization'), isFalse);
      expect(sent[2].headers.containsKey('Authorization'), isFalse);
    },
  );

  test('401 zahtjeva s tokenom poziva onUnauthorized tačno jednom', () async {
    var calls = 0;
    final client = _client(
      (_) async => http.Response('', 401),
      token: 'istekao',
      onUnauthorized: () => calls++,
    );

    final error = await _capture(client.get('/users/me'));

    expect(calls, 1);
    expect(error.statusCode, 401);
    expect(error.message, ApiClient.unauthorizedMessage);
  });

  test('401 bez tokena ne odjavljuje i prenosi poruku backenda', () async {
    var calls = 0;
    final client = _client(
      (_) async => _json({'message': 'Prijava nije uspjela.'}, 401),
      onUnauthorized: () => calls++,
    );

    final error = await _capture(client.post('/auth/login'));

    expect(calls, 0);
    expect(error.statusCode, 401);
    expect(error.message, 'Prijava nije uspjela.');
  });

  test('tijelo koje nije ErrorResponse daje generičku poruku', () async {
    final client = _client(
      (_) async => http.Response('<html>Bad gateway</html>', 502),
    );

    final error = await _capture(client.get('/api/cities'));

    expect(error.statusCode, 502);
    expect(error.message, ApiClient.unexpectedErrorMessage);
  });

  test('nedostupan server daje poruku o vezi', () async {
    final client = _client(
      (_) async => throw http.ClientException('Connection refused'),
    );

    final error = await _capture(client.get('/api/cities'));

    expect(error.statusCode, 0);
    expect(error.message, ApiClient.unavailableMessage);
  });
}

Future<ApiException> _capture(Future<Object?> call) async {
  try {
    await call;
  } on ApiException catch (e) {
    return e;
  }
  fail('Očekivan ApiException');
}
