import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../schedule/data/local_time.dart';
import 'dashboard.dart';

/// Pokazatelji administratora (`/admin/dashboard`).
class DashboardApi {
  const DashboardApi(this._api);

  final ApiClient _api;

  /// Period je po danu termina, obje granice uključene.
  Future<Dashboard> get(DateTime from, DateTime to) async => Dashboard.fromJson(
    await _api.get(
      '/admin/dashboard',
      query: {'dateFrom': dateJson(from), 'dateTo': dateJson(to)},
    ) as Map<String, dynamic>,
  );
}

final dashboardApiProvider = Provider<DashboardApi>(
  (ref) => DashboardApi(ref.watch(apiClientProvider)),
);
