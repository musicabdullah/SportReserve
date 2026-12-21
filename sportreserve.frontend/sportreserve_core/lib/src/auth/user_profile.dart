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
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
    firstName: json['firstName'] as String,
    lastName: json['lastName'] as String,
    username: json['username'] as String,
    email: json['email'] as String,
    phone: json['phone'] as String,
    cityName: json['cityName'] as String?,
    role: json['role'] as String,
  );

  final String firstName;
  final String lastName;
  final String username;
  final String email;
  final String phone;
  final String? cityName;
  final String role;

  String get fullName => '$firstName $lastName';
}
