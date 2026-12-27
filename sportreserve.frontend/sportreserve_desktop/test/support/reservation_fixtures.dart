/// Status rezervacije (`ReservationStatusResponse`).
Map<String, Object?> statusJson(
  int id,
  String name, {
  String? code,
  String color = '#475569',
  bool system = true,
  bool active = true,
}) => {
  'id': id,
  'name': name,
  'code': code,
  'description': null,
  'color': color,
  'countsTowardsValue': code != 'Cancelled',
  'isSystem': system,
  'isActive': active,
};

/// Sistemski statusi iz seeda i jedan dodatni ("Nije se pojavio").
List<Map<String, Object?>> statusesJson() => [
  statusJson(1, 'Na čekanju', code: 'Pending', color: '#C2410C'),
  statusJson(2, 'Potvrđena', code: 'Confirmed', color: '#1D4ED8'),
  statusJson(3, 'Završena', code: 'Completed', color: '#15803D'),
  statusJson(4, 'Otkazana', code: 'Cancelled', color: '#B91C1C'),
  statusJson(5, 'Nije se pojavio', color: '#6D28D9', system: false),
  statusJson(6, 'Stari status', system: false, active: false),
];

String _utc(DateTime value) => value.toUtc().toIso8601String();

/// Stavka liste (`ReservationResponse`) koja počinje u [start].
Map<String, Object?> reservationJson(
  int id, {
  required DateTime start,
  String number = 'R-2026-01482',
  int statusId = 2,
  String statusName = 'Potvrđena',
  String? statusCode = 'Confirmed',
  String statusColor = '#1D4ED8',
}) => {
  'id': id,
  'reservationNumber': number,
  'startUtc': _utc(start),
  'endUtc': _utc(start.add(const Duration(hours: 1))),
  'price': 60,
  'reservationStatusId': statusId,
  'statusName': statusName,
  'statusCode': statusCode,
  'statusColor': statusColor,
  'courtId': 5,
  'courtName': 'Teren A',
  'sportName': 'Mali fudbal',
  'sportsFacilityId': 1,
  'sportsFacilityName': 'SC Neretva',
  'userId': 3,
  'userFullName': 'Amra Hodžić',
  'userEmail': 'amra@example.com',
};

/// Detalj (`ReservationDetailsResponse`): historija od kreiranja do trenutnog statusa i jedan email.
Map<String, Object?> reservationDetailsJson(
  int id, {
  required DateTime start,
  String number = 'R-2026-01482',
  int statusId = 2,
  String statusName = 'Potvrđena',
  String? statusCode = 'Confirmed',
  String statusColor = '#1D4ED8',
}) {
  final created = start.subtract(const Duration(days: 3));
  return {
    ...reservationJson(
      id,
      start: start,
      number: number,
      statusId: statusId,
      statusName: statusName,
      statusCode: statusCode,
      statusColor: statusColor,
    ),
    'sportsFacilityAddress': 'Bulevar 1',
    'cityName': 'Mostar',
    'note': 'Donosimo svoje lopte',
    'holdExpiresUtc': _utc(created.add(const Duration(minutes: 10))),
    'confirmedAt': _utc(created.add(const Duration(minutes: 2))),
    'createdAt': _utc(created),
    'cancellationDeadlineUtc': _utc(start.subtract(const Duration(hours: 2))),
    'history': [
      {
        'changedAt': _utc(created),
        'oldStatusName': null,
        'newStatusName': 'Na čekanju',
        'newStatusColor': '#C2410C',
        'actor': 'User',
        'changedByName': 'Amra Hodžić',
        'reason': null,
      },
      {
        'changedAt': _utc(created.add(const Duration(minutes: 2))),
        'oldStatusName': 'Na čekanju',
        'newStatusName': 'Potvrđena',
        'newStatusColor': '#1D4ED8',
        'actor': 'User',
        'changedByName': 'Amra Hodžić',
        'reason': null,
      },
      if (statusCode != 'Confirmed')
        {
          'changedAt': _utc(start.add(const Duration(hours: 1))),
          'oldStatusName': 'Potvrđena',
          'newStatusName': statusName,
          'newStatusColor': statusColor,
          'actor': 'System',
          'changedByName': null,
          'reason': 'Termin je završen',
        },
    ],
    'notifications': [
      {
        'type': 'ReservationConfirmed',
        'status': 'Sent',
        'recipientEmail': 'amra@example.com',
        'attempts': 1,
        'createdAt': _utc(created.add(const Duration(minutes: 2))),
        'sentAt': _utc(created.add(const Duration(minutes: 3))),
      },
    ],
  };
}
