import 'dart:convert';

import 'package:flutter_riverpod/misc.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import 'facility_fixtures.dart';

class MemorySessionStorage implements SessionStorage {
  MemorySessionStorage([this.token]);

  StoredToken? token;

  @override
  Future<StoredToken?> read() async => token;

  @override
  Future<void> write(StoredToken value) async => token = value;

  @override
  Future<void> clear() async => token = null;
}

const Map<String, Object?> userJson = {
  'firstName': 'Amra',
  'lastName': 'Hodžić',
  'username': 'mobile',
  'email': 'mobile@example.com',
  'phone': '061 123 456',
  'cityName': 'Mostar',
  'role': 'Korisnik',
  'cityId': 1,
  'registeredAt': '2026-06-01T10:00:00Z',
  'reservationCount': 24,
  'hasImage': false,
};

StoredToken validToken() => StoredToken(
  token: 'token',
  expiresUtc: DateTime.now().toUtc().add(const Duration(hours: 1)),
);

http.Response jsonResponse(Object? body, int status) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// Aplikacija bez platformskog skladišta i bez mreže: [storage] glumi secure storage,
/// a [handler] backend.
List<Override> authOverrides({
  required SessionStorage storage,
  required MockClientHandler handler,
}) => [
  sessionStorageProvider.overrideWithValue(storage),
  httpClientProvider.overrideWithValue(MockClient(handler)),
  clientAppProvider.overrideWithValue(ClientApp.mobile),
];

/// Prijavljen korisnik: sačuvan token i `/users/me` koji ga prihvata.
List<Override> loggedInOverrides() => authOverrides(
  storage: MemorySessionStorage(validToken()),
  handler: (request) async => request.url.path == '/users/me'
      ? jsonResponse(userJson, 200)
      : homeResponse(request) ?? http.Response('', 204),
);
