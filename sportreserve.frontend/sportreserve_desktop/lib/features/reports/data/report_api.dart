import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../schedule/data/local_time.dart';
import 'report.dart';

/// Zbirni podaci za izvještaje (`/admin/reports`); PDF od njih pravi aplikacija.
class ReportApi {
  const ReportApi(this._api);

  final ApiClient _api;

  Future<ReservationsBySportReport> reservationsBySport(
    DateTime from,
    DateTime to,
    int? cityId,
  ) async => ReservationsBySportReport.fromJson(
    await _get('reservations-by-sport', from, to, cityId),
  );

  Future<ValueByFacilityReport> valueByFacility(
    DateTime from,
    DateTime to,
    int? cityId,
  ) async => ValueByFacilityReport.fromJson(
    await _get('value-by-facility', from, to, cityId),
  );

  /// Period je po danu termina, obje granice uključene; bez grada idu svi gradovi.
  Future<Map<String, dynamic>> _get(
    String report,
    DateTime from,
    DateTime to,
    int? cityId,
  ) async => await _api.get(
    '/admin/reports/$report',
    query: {
      'dateFrom': dateJson(from),
      'dateTo': dateJson(to),
      if (cityId != null) 'cityId': '$cityId',
    },
  ) as Map<String, dynamic>;
}

final reportApiProvider = Provider<ReportApi>(
  (ref) => ReportApi(ref.watch(apiClientProvider)),
);
