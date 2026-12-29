import 'dart:convert';

import 'package:flutter_riverpod/misc.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import 'dashboard_fixtures.dart';
import 'fake_backend.dart';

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

const Map<String, Object?> adminJson = {
  'firstName': 'Admin',
  'lastName': 'Test',
  'username': 'desktop',
  'email': 'desktop@example.com',
  'phone': '061 000 000',
  'cityName': null,
  'role': 'Administrator',
  'cityId': null,
  'registeredAt': '2026-06-01T10:00:00Z',
  'reservationCount': 0,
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
  clientAppProvider.overrideWithValue(ClientApp.desktop),
];

/// Prijavljen administrator: sačuvan token, `/users/me` koji ga prihvata i podaci početnog ekrana.
List<Override> loggedInOverrides() => authOverrides(
  storage: MemorySessionStorage(validToken()),
  handler: (request) async => switch (request.url.path) {
    '/users/me' => jsonResponse(adminJson, 200),
    '/admin/dashboard' => jsonResponse(dashboardJson(), 200),
    // Liste i šifarnici ostalih ekrana, prazni.
    _ when request.method == 'GET' => jsonResponse(pageJson([]), 200),
    _ => http.Response('', 204),
  },
);
