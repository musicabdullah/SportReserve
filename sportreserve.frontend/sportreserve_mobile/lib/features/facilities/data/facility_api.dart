import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import 'public_facility.dart';
import 'recommendation.dart';

/// Redoslijed liste; [apiValue] je `FacilitySortBy` na backendu.
enum FacilitySort {
  name('naziv', 'Name'),
  price('cijena', 'Price');

  const FacilitySort(this.label, this.apiValue);

  final String label;
  final String apiValue;
}

/// Objekti kako ih vidi korisnik, i šifarnici za filtere početnog ekrana.
class FacilityApi {
  const FacilityApi(this._api);

  // PagingRules.MaxPageSize na backendu: cijeli šifarnik u jednom pozivu.
  static const int _lookupPageSize = 100;

  final ApiClient _api;

  /// Pretraga, filteri i sortiranje idu na server; filter koji nije izabran se ne šalje.
  Future<PagedResult<PublicFacility>> search({
    required int page,
    required int pageSize,
    required FacilitySort sort,
    String fts = '',
    int? cityId,
    int? sportId,
    int? maxPrice,
  }) async {
    final json = await _api.get(
      '/facilities/public',
      query: {
        'page': '$page',
        'pageSize': '$pageSize',
        'sortBy': sort.apiValue,
        if (fts.isNotEmpty) 'fts': fts,
        if (cityId != null) 'cityId': '$cityId',
        if (sportId != null) 'sportId': '$sportId',
        if (maxPrice != null) 'maxPrice': '$maxPrice',
      },
    );
    return PagedResult.fromJson(
      json as Map<String, dynamic>,
      PublicFacility.fromJson,
    );
  }

  /// Backend ovim pozivom ujedno bilježi pregled objekta.
  Future<PublicFacilityDetails> getDetails(int id) async =>
      PublicFacilityDetails.fromJson(
        await _api.get('/facilities/public/$id') as Map<String, dynamic>,
      );

  /// Preporuke za prijavljenog korisnika, od najvećeg skora; koliko ih je određuje backend.
  Future<List<Recommendation>> getRecommendations() async => [
    for (final item in await _api.get('/recommendations') as List)
      Recommendation.fromJson(item as Map<String, dynamic>),
  ];

  Future<List<City>> getCities() => _lookup('/cities', City.fromJson);

  Future<List<Sport>> getSports() => _lookup('/sports', Sport.fromJson);

  // Korisniku backend vraća samo aktivne zapise.
  Future<List<T>> _lookup<T>(
    String path,
    T Function(Map<String, dynamic> json) fromJson,
  ) async {
    final json = await _api.get(
      path,
      query: {'page': '1', 'pageSize': '$_lookupPageSize'},
    );
    return PagedResult.fromJson(json as Map<String, dynamic>, fromJson).items;
  }
}

final facilityApiProvider = Provider<FacilityApi>(
  (ref) => FacilityApi(ref.watch(apiClientProvider)),
);
