/// Stavka liste rezervacija (`ReservationResponse`): desktop tabela i mobilne "Moje rezervacije".
/// Vrijeme je u UTC; prikaz ide kroz `DateFormatter`.
class Reservation {
  const Reservation({
    required this.id,
    required this.reservationNumber,
    required this.startUtc,
    required this.endUtc,
    required this.price,
    required this.reservationStatusId,
    required this.statusName,
    required this.statusCode,
    required this.statusColor,
    required this.courtId,
    required this.courtName,
    required this.sportName,
    required this.sportsFacilityId,
    required this.sportsFacilityName,
    required this.userId,
    required this.userFullName,
    required this.userEmail,
  });

  factory Reservation.fromJson(Map<String, dynamic> json) => Reservation(
    id: json['id'] as int,
    reservationNumber: json['reservationNumber'] as String,
    startUtc: DateTime.parse(json['startUtc'] as String),
    endUtc: DateTime.parse(json['endUtc'] as String),
    price: json['price'] as num,
    reservationStatusId: json['reservationStatusId'] as int,
    statusName: json['statusName'] as String,
    statusCode: json['statusCode'] as String?,
    statusColor: json['statusColor'] as String,
    courtId: json['courtId'] as int,
    courtName: json['courtName'] as String,
    sportName: json['sportName'] as String,
    sportsFacilityId: json['sportsFacilityId'] as int,
    sportsFacilityName: json['sportsFacilityName'] as String,
    userId: json['userId'] as int,
    userFullName: json['userFullName'] as String,
    userEmail: json['userEmail'] as String,
  );

  final int id;
  final String reservationNumber;
  final DateTime startUtc;
  final DateTime endUtc;
  final num price;
  final int reservationStatusId;
  final String statusName;

  /// Kod sistemskog statusa (`ReservationStatus.confirmedCode` …); `null` za dodatni status.
  final String? statusCode;

  /// Boja statusa u obliku `#RRGGBB`.
  final String statusColor;
  final int courtId;
  final String courtName;
  final String sportName;
  final int sportsFacilityId;
  final String sportsFacilityName;
  final int userId;
  final String userFullName;
  final String userEmail;
}

/// Detalj rezervacije (`ReservationDetailsResponse`). Obavještenja puni samo administratorski detalj.
class ReservationDetails {
  const ReservationDetails({
    required this.id,
    required this.reservationNumber,
    required this.startUtc,
    required this.endUtc,
    required this.price,
    required this.reservationStatusId,
    required this.statusName,
    required this.statusCode,
    required this.statusColor,
    required this.courtId,
    required this.courtName,
    required this.sportName,
    required this.sportsFacilityId,
    required this.sportsFacilityName,
    required this.sportsFacilityAddress,
    required this.cityName,
    required this.userId,
    required this.userFullName,
    required this.userEmail,
    required this.note,
    required this.holdExpiresUtc,
    required this.confirmedAt,
    required this.createdAt,
    required this.cancellationDeadlineUtc,
    required this.history,
    required this.notifications,
  });

  factory ReservationDetails.fromJson(Map<String, dynamic> json) =>
      ReservationDetails(
        id: json['id'] as int,
        reservationNumber: json['reservationNumber'] as String,
        startUtc: DateTime.parse(json['startUtc'] as String),
        endUtc: DateTime.parse(json['endUtc'] as String),
        price: json['price'] as num,
        reservationStatusId: json['reservationStatusId'] as int,
        statusName: json['statusName'] as String,
        statusCode: json['statusCode'] as String?,
        statusColor: json['statusColor'] as String,
        courtId: json['courtId'] as int,
        courtName: json['courtName'] as String,
        sportName: json['sportName'] as String,
        sportsFacilityId: json['sportsFacilityId'] as int,
        sportsFacilityName: json['sportsFacilityName'] as String,
        sportsFacilityAddress: json['sportsFacilityAddress'] as String,
        cityName: json['cityName'] as String,
        userId: json['userId'] as int,
        userFullName: json['userFullName'] as String,
        userEmail: json['userEmail'] as String,
        note: json['note'] as String?,
        holdExpiresUtc: DateTime.parse(json['holdExpiresUtc'] as String),
        confirmedAt: _parseNullable(json['confirmedAt']),
        createdAt: DateTime.parse(json['createdAt'] as String),
        cancellationDeadlineUtc: DateTime.parse(
          json['cancellationDeadlineUtc'] as String,
        ),
        history: [
          for (final item in json['history'] as List)
            ReservationHistoryEntry.fromJson(item as Map<String, dynamic>),
        ],
        notifications: [
          for (final item in json['notifications'] as List)
            ReservationNotification.fromJson(item as Map<String, dynamic>),
        ],
      );

  final int id;
  final String reservationNumber;
  final DateTime startUtc;
  final DateTime endUtc;
  final num price;
  final int reservationStatusId;
  final String statusName;
  final String? statusCode;
  final String statusColor;
  final int courtId;
  final String courtName;
  final String sportName;
  final int sportsFacilityId;
  final String sportsFacilityName;
  final String sportsFacilityAddress;
  final String cityName;
  final int userId;
  final String userFullName;
  final String userEmail;
  final String? note;
  final DateTime holdExpiresUtc;
  final DateTime? confirmedAt;
  final DateTime createdAt;
  final DateTime cancellationDeadlineUtc;
  final List<ReservationHistoryEntry> history;
  final List<ReservationNotification> notifications;
}

/// Jedan prelaz statusa (`ReservationHistoryResponse`).
class ReservationHistoryEntry {
  const ReservationHistoryEntry({
    required this.changedAt,
    required this.oldStatusName,
    required this.newStatusName,
    required this.newStatusColor,
    required this.actor,
    required this.changedByName,
    required this.reason,
  });

  factory ReservationHistoryEntry.fromJson(Map<String, dynamic> json) =>
      ReservationHistoryEntry(
        changedAt: DateTime.parse(json['changedAt'] as String),
        oldStatusName: json['oldStatusName'] as String?,
        newStatusName: json['newStatusName'] as String,
        newStatusColor: json['newStatusColor'] as String,
        actor: json['actor'] as String,
        changedByName: json['changedByName'] as String?,
        reason: json['reason'] as String?,
      );

  final DateTime changedAt;
  final String? oldStatusName;
  final String newStatusName;
  final String newStatusColor;

  /// `StatusChangeActor` kao tekst: `User`, `Admin` ili `System`.
  final String actor;
  final String? changedByName;

  /// Razlog otkazivanja iz šifarnika ili napomena sistema.
  final String? reason;

  String get actorLabel => switch (actor) {
    'User' => 'Korisnik',
    'Admin' => 'Administrator',
    'System' => 'Sistem',
    _ => actor,
  };
}

/// Email vezan za rezervaciju (`ReservationNotificationResponse`).
class ReservationNotification {
  const ReservationNotification({
    required this.type,
    required this.status,
    required this.recipientEmail,
    required this.attempts,
    required this.createdAt,
    required this.sentAt,
  });

  factory ReservationNotification.fromJson(Map<String, dynamic> json) =>
      ReservationNotification(
        type: json['type'] as String,
        status: json['status'] as String,
        recipientEmail: json['recipientEmail'] as String,
        attempts: json['attempts'] as int,
        createdAt: DateTime.parse(json['createdAt'] as String),
        sentAt: _parseNullable(json['sentAt']),
      );

  /// `EmailType` kao tekst.
  final String type;

  /// `EmailStatus` kao tekst.
  final String status;
  final String recipientEmail;
  final int attempts;
  final DateTime createdAt;
  final DateTime? sentAt;

  String get typeLabel => switch (type) {
    'PasswordReset' => 'Reset lozinke',
    'ReservationConfirmed' => 'Potvrda rezervacije',
    'ReservationCancelled' => 'Otkazivanje rezervacije',
    'AccountDeactivated' => 'Deaktivacija računa',
    _ => type,
  };

  String get statusLabel => switch (status) {
    'Pending' => 'Čeka slanje',
    'Sent' => 'Poslan',
    'Failed' => 'Nije poslan',
    _ => status,
  };
}

DateTime? _parseNullable(Object? value) =>
    value == null ? null : DateTime.parse(value as String);
