import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../models/affected_reservation.dart';
import 'api_exception.dart';

/// Jedini HTTP klijent prema SportReserve API-ju.
class ApiClient {
  ApiClient(
    this.baseUrl, {
    http.Client? client,
    this.tokenProvider,
    this.onUnauthorized,
    this.timeout = const Duration(seconds: 30),
  }) : _client = client ?? http.Client();

  static const String unauthorizedMessage =
      'Sesija je istekla. Prijavite se ponovo.';
  static const String unexpectedErrorMessage =
      'Došlo je do neočekivane greške. Pokušajte ponovo.';
  static const String unavailableMessage =
      'Server nije dostupan. Provjerite vezu i pokušajte ponovo.';

  final String baseUrl;
  final http.Client _client;
  final Duration timeout;

  /// Token prijavljenog korisnika; bez njega zahtjev ide bez zaglavlja Authorization.
  final String? Function()? tokenProvider;

  /// Poziva se na 401 zahtjeva koji je nosio token, da aplikacija odjavi korisnika.
  /// Anonimne rute (prijava, registracija, reset) token ne nose, pa njihov 401 ne odjavljuje.
  final void Function()? onUnauthorized;

  Future<Object?> get(String path, {Map<String, String>? query}) =>
      _send('GET', path, query: query);

  Future<Object?> post(String path, {Object? body}) =>
      _send('POST', path, body: body);

  Future<Object?> put(String path, {Object? body}) =>
      _send('PUT', path, body: body);

  Future<Object?> delete(String path) => _send('DELETE', path);

  /// Šalje jedan fajl kao `multipart/form-data`; [field] je naziv polja koje backend čita.
  Future<Object?> putFile(
    String path, {
    required String field,
    required Uint8List bytes,
    required String filename,
    required String contentType,
  }) async {
    final request = http.MultipartRequest('PUT', buildUri(path))
      ..files.add(
        http.MultipartFile.fromBytes(
          field,
          bytes,
          filename: filename,
          contentType: http.MediaType.parse(contentType),
        ),
      );
    return _decode(await _sendRequest(request));
  }

  /// Sadržaj fajla (npr. slika), bez čitanja kao JSON.
  Future<Uint8List> getBytes(String path) async =>
      (await _sendRequest(http.Request('GET', buildUri(path)))).bodyBytes;

  Uri buildUri(String path, {Map<String, String>? query}) {
    final base = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    final relative = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$base$relative');
    return query == null || query.isEmpty
        ? uri
        : uri.replace(queryParameters: query);
  }

  Future<Object?> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
  }) async {
    final request = http.Request(method, buildUri(path, query: query));
    if (body != null) {
      request.headers['Content-Type'] = 'application/json; charset=utf-8';
      request.body = jsonEncode(body);
    }
    return _decode(await _sendRequest(request));
  }

  static Object? _decode(http.Response response) {
    if (response.body.isEmpty) return null;
    try {
      return jsonDecode(response.body);
    } on FormatException {
      throw ApiException(response.statusCode, unexpectedErrorMessage);
    }
  }

  /// Dodaje token, šalje zahtjev i svaki neuspjeh pretvara u [ApiException].
  Future<http.Response> _sendRequest(http.BaseRequest request) async {
    request.headers['Accept'] = 'application/json';
    final token = tokenProvider?.call();
    final sentToken = token != null && token.isNotEmpty;
    if (sentToken) {
      request.headers['Authorization'] = 'Bearer $token';
    }

    final http.Response response;
    try {
      final streamed = await _client.send(request).timeout(timeout);
      response = await http.Response.fromStream(streamed).timeout(timeout);
    } on http.ClientException {
      throw const ApiException(0, unavailableMessage);
    } on SocketException {
      throw const ApiException(0, unavailableMessage);
    } on TimeoutException {
      throw const ApiException(0, unavailableMessage);
    }

    final status = response.statusCode;
    if (status >= 200 && status < 300) return response;

    if (status == HttpStatus.unauthorized) {
      if (sentToken) onUnauthorized?.call();
      throw _errorFrom(response, fallbackMessage: unauthorizedMessage);
    }

    throw _errorFrom(response, fallbackMessage: unexpectedErrorMessage);
  }

  // Backend vraća ErrorResponse: {"message": "...", "errors": {"polje": ["..."]}}, a uz 409 blokade i
  // "reservations": [{"reservationNumber", "userFullName", "startUtc", "endUtc"}].
  // Bez takvog tijela korisnik dobija fallbackMessage.
  static ApiException _errorFrom(
    http.Response response, {
    required String fallbackMessage,
  }) {
    final Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      return ApiException(response.statusCode, fallbackMessage);
    }

    if (decoded is! Map<String, dynamic> || decoded['message'] is! String) {
      return ApiException(response.statusCode, fallbackMessage);
    }

    final fieldErrors = <String, List<String>>{};
    final errors = decoded['errors'];
    if (errors is Map<String, dynamic>) {
      for (final entry in errors.entries) {
        final messages = entry.value;
        if (messages is List) {
          fieldErrors[entry.key] = messages.whereType<String>().toList();
        }
      }
    }

    return ApiException(
      response.statusCode,
      decoded['message'] as String,
      fieldErrors: fieldErrors,
      reservations: _reservationsFrom(decoded['reservations']),
    );
  }

  // Neispravna stavka se preskače: poruka greške je važnija od liste.
  static List<AffectedReservation> _reservationsFrom(Object? value) {
    if (value is! List) return const [];
    final reservations = <AffectedReservation>[];
    for (final item in value) {
      if (item is! Map<String, dynamic>) continue;
      try {
        reservations.add(AffectedReservation.fromJson(item));
      } on TypeError {
        continue;
      } on FormatException {
        continue;
      }
    }
    return reservations;
  }
}
