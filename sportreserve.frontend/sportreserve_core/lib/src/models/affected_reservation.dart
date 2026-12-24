/// Aktivna rezervacija zbog koje je backend odbio izmjenu (npr. blokadu termina), iz polja
/// `reservations` u `ErrorResponse`. Vrijeme je u UTC; prikaz ide kroz `DateFormatter`.
class AffectedReservation {
  const AffectedReservation({
    required this.reservationNumber,
    required this.userFullName,
    required this.startUtc,
    required this.endUtc,
  });

  factory AffectedReservation.fromJson(Map<String, dynamic> json) =>
      AffectedReservation(
        reservationNumber: json['reservationNumber'] as String,
        userFullName: json['userFullName'] as String,
        startUtc: DateTime.parse(json['startUtc'] as String),
        endUtc: DateTime.parse(json['endUtc'] as String),
      );

  final String reservationNumber;
  final String userFullName;
  final DateTime startUtc;
  final DateTime endUtc;
}
