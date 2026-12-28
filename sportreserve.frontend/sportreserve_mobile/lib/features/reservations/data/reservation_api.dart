import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import 'court_slot.dart';

/// Termini terena i rezervacije prijavljenog korisnika.
class ReservationApi {
  const ReservationApi(this._api);

  final ApiClient _api;

  /// Termini terena za [date]; važi samo datum, u zoni objekta.
  Future<List<CourtSlot>> getSlots(int courtId, DateTime date) async {
    final json = await _api.get(
      '/courts/$courtId/slots',
      query: {'date': _dateJson(date)},
    );
    return [
      for (final slot in json as List)
        CourtSlot.fromJson(slot as Map<String, dynamic>),
    ];
  }

  /// Zadržava termin: rezervacija nastaje na čekanju i mora se potvrditi u roku.
  Future<ReservationDetails> hold({
    required int courtId,
    required DateTime startUtc,
  }) async => _details(
    await _api.post(
      '/reservations',
      body: {'courtId': courtId, 'startUtc': startUtc.toIso8601String()},
    ),
  );

  Future<ReservationDetails> getById(int id) async =>
      _details(await _api.get('/reservations/$id'));

  Future<ReservationDetails> confirm(int id, {required String note}) async =>
      _details(
        await _api.post(
          '/reservations/$id/confirm',
          body: {'note': note.trim().isEmpty ? null : note},
        ),
      );

  Future<void> cancel(int id) =>
      _api.post('/reservations/$id/cancel', body: const <String, Object?>{});

  static ReservationDetails _details(Object? json) =>
      ReservationDetails.fromJson(json as Map<String, dynamic>);

  // Backend `DateOnly`: "yyyy-MM-dd".
  static String _dateJson(DateTime date) =>
      date.toIso8601String().substring(0, 10);
}

final reservationApiProvider = Provider<ReservationApi>(
  (ref) => ReservationApi(ref.watch(apiClientProvider)),
);
