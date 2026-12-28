import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import 'court_slot.dart';

/// Kartice ekrana "Moje rezervacije"; [apiValue] je `MyReservationTab` na backendu.
enum MyReservationTab {
  all('Sve', 'All'),
  upcoming('Predstojeće', 'Upcoming'),
  completed('Završene', 'Completed'),
  cancelled('Otkazane', 'Cancelled');

  const MyReservationTab(this.label, this.apiValue);

  final String label;
  final String apiValue;
}

/// Termini terena i rezervacije prijavljenog korisnika.
class ReservationApi {
  const ReservationApi(this._api);

  // PagingRules.MaxPageSize na backendu: cijeli šifarnik u jednom pozivu.
  static const int _lookupPageSize = 100;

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

  /// Vlastite rezervacije. Od [month] važe godina i mjesec; filter koji nije izabran se ne šalje.
  Future<PagedResult<Reservation>> getMine({
    required int page,
    required int pageSize,
    required MyReservationTab tab,
    DateTime? month,
    int? sportId,
  }) async {
    final json = await _api.get(
      '/reservations',
      query: {
        'page': '$page',
        'pageSize': '$pageSize',
        'tab': tab.apiValue,
        if (month != null) ...{
          'year': '${month.year}',
          'month': '${month.month}',
        },
        if (sportId != null) 'sportId': '$sportId',
      },
    );
    return PagedResult.fromJson(
      json as Map<String, dynamic>,
      Reservation.fromJson,
    );
  }

  Future<ReservationDetails> getById(int id) async =>
      _details(await _api.get('/reservations/$id'));

  Future<ReservationDetails> confirm(int id, {required String note}) async =>
      _details(
        await _api.post(
          '/reservations/$id/confirm',
          body: {'note': note.trim().isEmpty ? null : note},
        ),
      );

  Future<ReservationDetails> cancel(int id, {int? reasonId}) async => _details(
    await _api.post(
      '/reservations/$id/cancel',
      body: {'cancellationReasonId': reasonId},
    ),
  );

  /// Korisniku backend vraća samo aktivne razloge.
  Future<List<ReferenceItem>> getCancellationReasons() async {
    final json = await _api.get(
      '/cancellation-reasons',
      query: {'page': '1', 'pageSize': '$_lookupPageSize'},
    );
    return PagedResult.fromJson(
      json as Map<String, dynamic>,
      ReferenceItem.fromJson,
    ).items;
  }

  static ReservationDetails _details(Object? json) =>
      ReservationDetails.fromJson(json as Map<String, dynamic>);

  // Backend `DateOnly`: "yyyy-MM-dd".
  static String _dateJson(DateTime date) =>
      date.toIso8601String().substring(0, 10);
}

final reservationApiProvider = Provider<ReservationApi>(
  (ref) => ReservationApi(ref.watch(apiClientProvider)),
);
