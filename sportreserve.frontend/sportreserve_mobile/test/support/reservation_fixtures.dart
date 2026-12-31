import 'auth_overrides.dart';
import 'facility_fixtures.dart';
import 'fake_backend.dart';

/// Sutra u [hour] po lokalnom vremenu, da očekivani tekst ne zavisi od zone računara.
DateTime tomorrowAt(int hour) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day + 1, hour);
}

String _utc(DateTime value) => value.toUtc().toIso8601String();

/// Termin od jednog sata (`SlotResponse`).
Map<String, Object?> slotJson(int hour, {String status = 'Free'}) => {
  'startUtc': _utc(tomorrowAt(hour)),
  'endUtc': _utc(tomorrowAt(hour + 1)),
  'status': status,
  'price': 60,
};

(int, String, String) _status(String code) => switch (code) {
  'Pending' => (1, 'Na čekanju', '#C2410C'),
  'Confirmed' => (2, 'Potvrđena', '#1D4ED8'),
  'Completed' => (3, 'Završena', '#475569'),
  _ => (4, 'Otkazana', '#B91C1C'),
};

/// Stavka liste (`ReservationResponse`), jedan sat od [start].
Map<String, Object?> reservationItemJson(
  int id, {
  String status = 'Confirmed',
  DateTime? start,
  String facilityName = 'SC Neretva',
  String courtName = 'Teren A',
}) {
  final (statusId, name, color) = _status(status);
  final from = start ?? tomorrowAt(19);
  return {
    'id': id,
    'reservationNumber': 'R-2026-${'$id'.padLeft(5, '0')}',
    'startUtc': _utc(from),
    'endUtc': _utc(from.add(const Duration(hours: 1))),
    'price': 60,
    'reservationStatusId': statusId,
    'statusName': name,
    'statusCode': status,
    'statusColor': color,
    'courtId': 101,
    'courtName': courtName,
    'sportName': 'Mali fudbal',
    'sportsFacilityId': 1,
    'sportsFacilityName': facilityName,
    'userId': 3,
    'userFullName': 'Amra Hodžić',
    'userEmail': 'mobile@example.com',
  };
}

/// Prelaz statusa (`ReservationHistoryResponse`).
Map<String, Object?> historyJson(
  String status, {
  String actor = 'User',
  String? changedByName,
  String? reason,
}) {
  final (_, name, color) = _status(status);
  return {
    'changedAt': _utc(DateTime(2026, 10, 14, 9, 12)),
    'oldStatusName': null,
    'newStatusName': name,
    'newStatusColor': color,
    'actor': actor,
    'changedByName': changedByName,
    'reason': reason,
  };
}

/// "Moje rezervacije" s jednom potvrđenom rezervacijom (id 7) i razlozima otkazivanja. Poslije
/// otkazivanja lista i detalj vraćaju status "Otkazana".
FakeBackend myReservationsBackend() {
  final backend = bookingBackend();
  var status = 'Confirmed';
  backend.responses['GET /reservations'] = (_) =>
      jsonResponse(pageJson([reservationItemJson(7, status: status)]), 200);
  backend.responses['GET /reservations/7'] = (_) =>
      jsonResponse(reservationJson(status: status), 200);
  backend.responses['POST /reservations/7/cancel'] = (_) {
    status = 'Cancelled';
    return jsonResponse(reservationJson(status: status), 200);
  };
  backend.responses['GET /cancellation-reasons'] = (_) => jsonResponse(
    pageJson([
      {'id': 31, 'name': 'Spriječenost igrača', 'isActive': true},
      {'id': 32, 'name': 'Promjena plana', 'isActive': true},
    ]),
    200,
  );
  return backend;
}

/// Rezervacija termina u 19:00 (`ReservationDetailsResponse`), zadržana na [hold].
Map<String, Object?> reservationJson({
  String status = 'Pending',
  Duration hold = const Duration(minutes: 10),
  String facilityName = 'SC Neretva',
  String address = 'Bulevar 12',
  String? note,
  DateTime? deadline,
  List<Map<String, Object?>> history = const [],
}) {
  // Sat backenda namjerno kasni: odbrojavanje ne smije zavisiti od razlike satova.
  final created = DateTime.now().subtract(const Duration(hours: 3));
  final (id, name, color) = _status(status);
  return {
    'id': 7,
    'reservationNumber': 'R-2026-01482',
    'startUtc': _utc(tomorrowAt(19)),
    'endUtc': _utc(tomorrowAt(20)),
    'price': 60,
    'reservationStatusId': id,
    'statusName': name,
    'statusCode': status,
    'statusColor': color,
    'courtId': 101,
    'courtName': 'Teren A',
    'sportName': 'Mali fudbal',
    'sportsFacilityId': 1,
    'sportsFacilityName': facilityName,
    'sportsFacilityAddress': address,
    'cityName': 'Mostar',
    'userId': 3,
    'userFullName': 'Amra Hodžić',
    'userEmail': 'mobile@example.com',
    'note': note,
    'holdExpiresUtc': _utc(created.add(hold)),
    'createdAt': _utc(created),
    'cancellationDeadlineUtc': _utc(deadline ?? tomorrowAt(17)),
    'history': history,
    'notifications': <Object?>[],
  };
}

/// Objekat s terminima sva tri stanja, zadržavanjem, potvrdom i otkazivanjem koji uspijevaju.
FakeBackend bookingBackend() {
  final backend = homeBackend();
  backend.responses['GET /facilities/public/1'] = (_) =>
      jsonResponse(facilityDetailsJson(), 200);
  for (final courtId in [101, 102, 103]) {
    backend.responses['GET /courts/$courtId/slots'] = (_) => jsonResponse([
      slotJson(8, status: 'Blocked'),
      slotJson(10, status: 'Booked'),
      slotJson(18),
      slotJson(19),
    ], 200);
  }
  backend.responses['POST /reservations'] = (_) =>
      jsonResponse(reservationJson(), 201);
  backend.responses['POST /reservations/7/confirm'] = (_) =>
      jsonResponse(reservationJson(status: 'Confirmed'), 200);
  backend.responses['POST /reservations/7/cancel'] = (_) =>
      jsonResponse(reservationJson(status: 'Cancelled'), 200);
  return backend;
}
