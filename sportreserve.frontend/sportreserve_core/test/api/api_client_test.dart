import 'dart:convert';
import 'dart:typed_data';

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
    expect(error.reservations, isEmpty);
  });

  test('409 blokade prenosi listu pogođenih rezervacija', () async {
    final client = _client(
      (_) async => _json({
        'message': 'Blokada se preklapa s aktivnim rezervacijama (2).',
        'reservations': [
          {
            'reservationNumber': 'R-2026-00001',
            'userFullName': 'Amar Hodžić',
            'startUtc': '2026-12-28T17:00:00Z',
            'endUtc': '2026-12-28T18:00:00Z',
          },
          {
            'reservationNumber': 'R-2026-00002',
            'userFullName': 'Lejla Begić',
            'startUtc': '2026-12-28T18:00:00Z',
            'endUtc': '2026-12-28T19:00:00Z',
          },
        ],
      }, 409),
    );

    final error = await _capture(client.post('/api/court-blocks'));

    expect(error.reservations, hasLength(2));
    final first = error.reservations.first;
    expect(first.reservationNumber, 'R-2026-00001');
    expect(first.userFullName, 'Amar Hodžić');
    expect(first.startUtc, DateTime.utc(2026, 12, 28, 17));
    expect(first.endUtc, DateTime.utc(2026, 12, 28, 18));
  });

  test('neispravna stavka liste rezervacija se preskače', () async {
    final client = _client(
      (_) async => _json({
        'message': 'Blokada se preklapa s aktivnim rezervacijama (1).',
        'reservations': [
          {'reservationNumber': 'R-2026-00003'},
          'tekst',
          {
            'reservationNumber': 'R-2026-00004',
            'userFullName': 'Amar Hodžić',
            'startUtc': 'nije datum',
            'endUtc': '2026-12-28T18:00:00Z',
          },
          {
            'reservationNumber': 'R-2026-00005',
            'userFullName': 'Lejla Begić',
            'startUtc': '2026-12-28T18:00:00Z',
            'endUtc': '2026-12-28T19:00:00Z',
          },
        ],
      }, 409),
    );

    final error = await _capture(client.post('/api/court-blocks'));

    expect(error.message, 'Blokada se preklapa s aktivnim rezervacijama (1).');
    expect(error.reservations.map((r) => r.reservationNumber), [
      'R-2026-00005',
    ]);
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

  test('putFile šalje token, polje, tip i sadržaj fajla', () async {
    late http.Request sent;
    final client = _client((request) async {
      sent = request;
      return http.Response('', 204);
    }, token: 'abc');

    final result = await client.putFile(
      '/users/me/image',
      field: 'image',
      bytes: Uint8List.fromList(utf8.encode('sadrzaj')),
      filename: 'profil.png',
      contentType: 'image/png',
    );

    expect(result, isNull);
    expect(sent.method, 'PUT');
    expect(sent.headers['Authorization'], 'Bearer abc');
    expect(sent.body, contains('name="image"; filename="profil.png"'));
    expect(sent.body.toLowerCase(), contains('content-type: image/png'));
    expect(sent.body, contains('sadrzaj'));
  });

  test('getBytes vraća bajtove bez čitanja kao JSON', () async {
    final client = _client((_) async => http.Response.bytes([1, 2, 255], 200));

    expect(await client.getBytes('/users/me/image'), [1, 2, 255]);
  });

  test('getBytes na 401 odjavljuje i vraća poruku', () async {
    var unauthorized = 0;
    final client = _client(
      (_) async => http.Response('', 401),
      token: 'abc',
      onUnauthorized: () => unauthorized++,
    );

    final error = await _capture(client.getBytes('/users/me/image'));

    expect(error.message, ApiClient.unauthorizedMessage);
    expect(unauthorized, 1);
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
