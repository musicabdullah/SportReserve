/// Red liste korisnika (`UserResponse`).
Map<String, Object?> userJson(
  int id, {
  String firstName = 'Amra',
  String lastName = 'Hodžić',
  String email = 'amra@example.com',
  String? cityName = 'Mostar',
  bool active = true,
  bool hasImage = false,
}) => {
  'id': id,
  'firstName': firstName,
  'lastName': lastName,
  'email': email,
  'phone': '061 123 456',
  'cityName': cityName,
  'isActive': active,
  'registeredAt': '2026-06-01T10:00:00Z',
  'hasImage': hasImage,
};

/// Detalj (`UserDetailsResponse`) s brojem predstojećih rezervacija [upcoming].
Map<String, Object?> userDetailsJson(
  int id, {
  bool active = true,
  int upcoming = 2,
}) => {
  ...userJson(id, active: active),
  'username': 'amra.hodzic',
  'upcomingReservationCount': upcoming,
  'reservationCounts': [
    {'statusName': 'Otkazana', 'statusColor': '#B91C1C', 'count': 1},
    {'statusName': 'Završena', 'statusColor': '#15803D', 'count': 7},
  ],
};
