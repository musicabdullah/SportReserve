import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

typedef JsonFactory<T> = T Function(Map<String, dynamic> json);

/// CRUD preko ruta oblika `/<resource>` i `/<resource>/{id}`: šifarnici (task 12), objekti i tereni (task 14).
class ReferenceApi {
  const ReferenceApi(this._api);

  final ApiClient _api;

  /// Lista uvijek ide sa stranicom; `fts`, `isActive` i [filters] (npr. `cityId`) samo kad su zadani.
  Future<PagedResult<T>> search<T>(
    String resource,
    JsonFactory<T> fromJson, {
    required int page,
    required int pageSize,
    String fts = '',
    bool? isActive,
    Map<String, String> filters = const {},
  }) async {
    final json = await _api.get(
      '/$resource',
      query: {
        'page': '$page',
        'pageSize': '$pageSize',
        if (fts.isNotEmpty) 'fts': fts,
        if (isActive != null) 'isActive': '$isActive',
        ...filters,
      },
    );
    return PagedResult.fromJson(json as Map<String, dynamic>, fromJson);
  }

  Future<T> getById<T>(
    String resource,
    int id,
    JsonFactory<T> fromJson,
  ) async => fromJson(await _api.get('/$resource/$id') as Map<String, dynamic>);

  Future<T> insert<T>(
    String resource,
    Map<String, Object?> body,
    JsonFactory<T> fromJson,
  ) async => fromJson(
    await _api.post('/$resource', body: body) as Map<String, dynamic>,
  );

  Future<T> update<T>(
    String resource,
    int id,
    Map<String, Object?> body,
    JsonFactory<T> fromJson,
  ) async => fromJson(
    await _api.put('/$resource/$id', body: body) as Map<String, dynamic>,
  );

  Future<void> delete(String resource, int id) => _api.delete('/$resource/$id');

  /// Koji od zapisa [ids] su u upotrebi, pa ih backend ne da obrisati.
  Future<Set<int>> usedIds(String resource, Iterable<int> ids) async {
    final query = ids.map((id) => 'ids=$id').join('&');
    final used = await _api.get('/$resource/used-ids?$query');
    return {...(used as List<dynamic>).cast<int>()};
  }
}

final referenceApiProvider = Provider<ReferenceApi>(
  (ref) => ReferenceApi(ref.watch(apiClientProvider)),
);
