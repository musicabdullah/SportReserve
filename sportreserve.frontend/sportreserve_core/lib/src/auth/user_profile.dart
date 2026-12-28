/// Prijavljeni korisnik, kako ga vraća backend `UserProfileResponse`.
class UserProfile {
  const UserProfile({
    required this.firstName,
    required this.lastName,
    required this.username,
    required this.email,
    required this.phone,
    required this.cityName,
    required this.role,
    required this.cityId,
    required this.registeredAt,
    required this.reservationCount,
    required this.hasImage,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
    firstName: json['firstName'] as String,
    lastName: json['lastName'] as String,
    username: json['username'] as String,
    email: json['email'] as String,
    phone: json['phone'] as String,
    cityName: json['cityName'] as String?,
    role: json['role'] as String,
    cityId: json['cityId'] as int?,
    registeredAt: DateTime.parse(json['registeredAt'] as String),
    reservationCount: json['reservationCount'] as int,
    hasImage: json['hasImage'] as bool,
  );

  final String firstName;
  final String lastName;
  final String username;
  final String email;
  final String phone;
  final String? cityName;
  final String role;
  final int? cityId;
  final DateTime registeredAt;

  /// Rezervacije koje su bile potvrđene, kao u "Moje rezervacije".
  final int reservationCount;

  /// Sama slika se čita posebnim pozivom.
  final bool hasImage;

  String get fullName => '$firstName $lastName';
}
