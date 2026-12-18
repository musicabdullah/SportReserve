import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'api_exception.dart';

/// Jedini HTTP klijent prema SportReserve API-ju.
class ApiClient {
  ApiClient(
    this.baseUrl, {
    http.Client? client,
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

  /// Poziva se na svaki 401, da aplikacija odjavi korisnika.
  final void Function()? onUnauthorized;

  Future<Object?> get(String path, {Map<String, String>? query}) =>
      _send('GET', path, query: query);

  Future<Object?> post(String path, {Object? body}) =>
      _send('POST', path, body: body);

  Future<Object?> put(String path, {Object? body}) =>
      _send('PUT', path, body: body);

  Future<Object?> delete(String path) => _send('DELETE', path);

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
    final request = http.Request(method, buildUri(path, query: query))
      ..headers['Accept'] = 'application/json';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json; charset=utf-8';
      request.body = jsonEncode(body);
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
    if (status >= 200 && status < 300) {
      if (response.body.isEmpty) return null;
      try {
        return jsonDecode(response.body);
      } on FormatException {
        throw ApiException(status, unexpectedErrorMessage);
      }
    }

    if (status == HttpStatus.unauthorized) {
      onUnauthorized?.call();
      throw const ApiException(HttpStatus.unauthorized, unauthorizedMessage);
    }

    throw _errorFrom(response);
  }

  // Backend vraća ErrorResponse: {"message": "...", "errors": {"polje": ["..."]}}.
  static ApiException _errorFrom(http.Response response) {
    final Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      return ApiException(response.statusCode, unexpectedErrorMessage);
    }

    if (decoded is! Map<String, dynamic> || decoded['message'] is! String) {
      return ApiException(response.statusCode, unexpectedErrorMessage);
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
    );
  }
}
