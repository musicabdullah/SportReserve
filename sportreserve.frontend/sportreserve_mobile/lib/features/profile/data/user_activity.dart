import 'package:sportreserve_core/sportreserve_core.dart';

/// Događaj iz historije rezervacija; [apiValue] je `UserActivityType` na backendu.
enum UserActivityType {
  created('Rezervacija kreirana', 'Created'),
  cancelled('Rezervacija otkazana', 'Cancelled'),
  completed('Termin završen', 'Completed');

  const UserActivityType(this.label, this.apiValue);

  factory UserActivityType.fromApi(String value) =>
      values.firstWhere((type) => type.apiValue == value);

  final String label;
  final String apiValue;
}

/// Stavka historije aktivnosti (`UserActivityItemResponse`).
class UserActivity {
  const UserActivity({
    required this.occurredAt,
    required this.type,
    required this.reservationId,
    required this.sportsFacilityName,
    required this.courtName,
    required this.sportName,
    required this.startUtc,
    required this.reason,
  });

  factory UserActivity.fromJson(Map<String, dynamic> json) => UserActivity(
    occurredAt: DateTime.parse(json['occurredAt'] as String),
    type: UserActivityType.fromApi(json['type'] as String),
    reservationId: json['reservationId'] as int,
    sportsFacilityName: json['sportsFacilityName'] as String,
    courtName: json['courtName'] as String,
    sportName: json['sportName'] as String,
    startUtc: DateTime.parse(json['startUtc'] as String),
    reason: json['reason'] as String?,
  );

  final DateTime occurredAt;
  final UserActivityType type;
  final int reservationId;
  final String sportsFacilityName;
  final String courtName;
  final String sportName;
  final DateTime startUtc;
  final String? reason;
}

/// Sažetak cijelog izabranog perioda, ne samo učitanih stavki.
class UserActivitySummary {
  const UserActivitySummary({
    required this.completedCount,
    required this.cancelledCount,
    required this.topSportName,
  });

  factory UserActivitySummary.fromJson(Map<String, dynamic> json) =>
      UserActivitySummary(
        completedCount: json['completedCount'] as int,
        cancelledCount: json['cancelledCount'] as int,
        topSportName: json['topSportName'] as String?,
      );

  final int completedCount;
  final int cancelledCount;
  final String? topSportName;
}

/// Odgovor `GET /users/me/activity`.
typedef UserActivityPage = ({
  PagedResult<UserActivity> activities,
  UserActivitySummary summary,
});
