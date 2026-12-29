import 'reservation_fixtures.dart';

/// `DashboardResponse` za prva tri dana decembra 2026.
Map<String, Object?> dashboardJson({
  int reservationCount = 6,
  List<Map<String, Object?>>? recentReservations,
}) => {
  'dateFrom': '2026-12-01',
  'dateTo': '2026-12-03',
  'facilityCount': 14,
  'activeFacilityCount': 13,
  'courtCount': 38,
  'activeCourtCount': 35,
  'userCount': 512,
  'newUserCount': 27,
  'reservationCount': reservationCount,
  'cancelledPercentage': reservationCount == 0 ? 0 : 16.7,
  'reservationsByDay': [
    {'date': '2026-12-01', 'count': reservationCount == 0 ? 0 : 4},
    {'date': '2026-12-02', 'count': 0},
    {'date': '2026-12-03', 'count': reservationCount == 0 ? 0 : 2},
  ],
  'reservationsBySport': [
    if (reservationCount > 0) ...[
      {'sportName': 'Mali fudbal', 'count': 4, 'percentage': 66.7},
      {'sportName': 'Tenis', 'count': 2, 'percentage': 33.3},
    ],
  ],
  'recentReservations':
      recentReservations ??
      [reservationJson(7, start: DateTime.utc(2026, 11, 28, 18))],
};
