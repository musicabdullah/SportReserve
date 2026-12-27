import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

/// Akcije administratora nad rezervacijom (`/admin/reservations/{id}/...`). Lista i detalj idu kroz
/// `ReferenceApi` s resursom [resource], jer imaju isti oblik ruta.
class AdminReservationApi {
  const AdminReservationApi(this._api);

  static const String resource = 'admin/reservations';

  final ApiClient _api;

  /// Otkazivanje potvrđene predstojeće rezervacije; korisnik dobija email s razlogom.
  Future<ReservationDetails> cancel(int id, int cancellationReasonId) async =>
      ReservationDetails.fromJson(
        await _api.post(
          '/$resource/$id/cancel',
          body: {'cancellationReasonId': cancellationReasonId},
        ) as Map<String, dynamic>,
      );

  /// Dodatni status završene rezervacije; prazna napomena ide kao `null`.
  Future<ReservationDetails> changeStatus(
    int id,
    int reservationStatusId,
    String note,
  ) async => ReservationDetails.fromJson(
    await _api.post(
      '/$resource/$id/status',
      body: {
        'reservationStatusId': reservationStatusId,
        'note': note.trim().isEmpty ? null : note.trim(),
      },
    ) as Map<String, dynamic>,
  );
}

final adminReservationApiProvider = Provider<AdminReservationApi>(
  (ref) => AdminReservationApi(ref.watch(apiClientProvider)),
);
