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

/// Rezervacija termina u 19:00 (`ReservationDetailsResponse`), zadržana na [hold].
Map<String, Object?> reservationJson({
  String status = 'Pending',
  Duration hold = const Duration(minutes: 10),
  String facilityName = 'SC Neretva',
  String address = 'Bulevar 12',
  String? note,
}) {
  // Sat backenda namjerno kasni: odbrojavanje ne smije zavisiti od razlike satova.
  final created = DateTime.now().subtract(const Duration(hours: 3));
  final (id, name, color) = switch (status) {
    'Pending' => (1, 'Na čekanju', '#C2410C'),
    'Confirmed' => (2, 'Potvrđena', '#1D4ED8'),
    _ => (4, 'Otkazana', '#B91C1C'),
  };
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
    'confirmedAt': status == 'Confirmed' ? _utc(created) : null,
    'createdAt': _utc(created),
    'cancellationDeadlineUtc': _utc(tomorrowAt(17)),
    'history': <Object?>[],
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
