/// Red liste korisnika (`UserResponse`).
class AppUser {
  const AppUser({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.phone,
    required this.cityName,
    required this.isActive,
    required this.registeredAt,
    required this.hasImage,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
    id: json['id'] as int,
    firstName: json['firstName'] as String,
    lastName: json['lastName'] as String,
    email: json['email'] as String,
    phone: json['phone'] as String,
    cityName: json['cityName'] as String?,
    isActive: json['isActive'] as bool,
    registeredAt: DateTime.parse(json['registeredAt'] as String),
    hasImage: json['hasImage'] as bool,
  );

  final int id;
  final String firstName;
  final String lastName;
  final String email;
  final String phone;
  final String? cityName;
  final bool isActive;
  final DateTime registeredAt;

  /// Sama slika se čita posebnim pozivom.
  final bool hasImage;

  String get fullName => '$firstName $lastName';
}

/// Detalj korisnika (`UserDetailsResponse`).
class AppUserDetails {
  const AppUserDetails({
    required this.firstName,
    required this.lastName,
    required this.username,
    required this.email,
    required this.phone,
    required this.cityName,
    required this.isActive,
    required this.registeredAt,
    required this.upcomingReservationCount,
    required this.reservationCounts,
  });

  factory AppUserDetails.fromJson(Map<String, dynamic> json) => AppUserDetails(
    firstName: json['firstName'] as String,
    lastName: json['lastName'] as String,
    username: json['username'] as String,
    email: json['email'] as String,
    phone: json['phone'] as String,
    cityName: json['cityName'] as String?,
    isActive: json['isActive'] as bool,
    registeredAt: DateTime.parse(json['registeredAt'] as String),
    upcomingReservationCount: json['upcomingReservationCount'] as int,
    reservationCounts: [
      for (final item in json['reservationCounts'] as List)
        ReservationStatusCount.fromJson(item as Map<String, dynamic>),
    ],
  );

  final String firstName;
  final String lastName;
  final String username;
  final String email;
  final String phone;
  final String? cityName;
  final bool isActive;
  final DateTime registeredAt;

  /// Rezervacije koje bi deaktivacija otkazala, i one na čekanju.
  final int upcomingReservationCount;

  /// Samo rezervacije koje su bile potvrđene, kao u historiji.
  final List<ReservationStatusCount> reservationCounts;

  String get fullName => '$firstName $lastName';
}

class ReservationStatusCount {
  const ReservationStatusCount({
    required this.statusName,
    required this.statusColor,
    required this.count,
  });

  factory ReservationStatusCount.fromJson(Map<String, dynamic> json) =>
      ReservationStatusCount(
        statusName: json['statusName'] as String,
        statusColor: json['statusColor'] as String,
        count: json['count'] as int,
      );

  final String statusName;
  final String statusColor;
  final int count;
}
