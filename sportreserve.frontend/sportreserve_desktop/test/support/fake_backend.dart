import 'dart:async';

import 'package:http/http.dart' as http;

/// Zahtjevi koje je ekran poslao i odgovori koje backend vraća, po metodi i putanji.
class FakeBackend {
  final requests = <http.Request>[];
  final responses = <String, FutureOr<http.Response> Function(http.Request)>{};

  Future<http.Response> handle(http.Request request) async {
    requests.add(request);
    final key = '${request.method} ${request.url.path}';
    final respond = responses[key];
    // Podrazumijevano se nijedan zapis ne koristi.
    if (respond == null && key.endsWith('/used-ids')) {
      return http.Response('[]', 200);
    }
    if (respond == null) throw StateError('Neočekivan zahtjev: $key');
    return await respond(request);
  }

  List<http.Request> sent(String method, String path) =>
      requests.where((r) => r.method == method && r.url.path == path).toList();
}

/// `PagedResult` s jednom stranicom.
Map<String, Object?> pageJson(List<Map<String, Object?>> items) => {
  'items': items,
  'totalCount': items.length,
  'page': 1,
  'pageSize': 20,
};
