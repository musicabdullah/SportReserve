import 'user_profile.dart';

/// Token iz secure storagea, bez profila: profil se pri svakom startu čita s `GET /users/me`.
class StoredToken {
  const StoredToken({required this.token, required this.expiresUtc});

  factory StoredToken.fromJson(Map<String, dynamic> json) => StoredToken(
    token: json['token'] as String,
    expiresUtc: DateTime.parse(json['expiresUtc'] as String).toUtc(),
  );

  final String token;
  final DateTime expiresUtc;

  bool get isExpired => !expiresUtc.isAfter(DateTime.now().toUtc());

  Map<String, String> toJson() => {
    'token': token,
    'expiresUtc': expiresUtc.toIso8601String(),
  };
}

/// Prijavljena sesija: token i korisnik kojem pripada.
class AuthSession {
  const AuthSession({required this.token, required this.user});

  /// Čita backend `AuthResponse` (`token`, `expiresUtc`, `user`).
  factory AuthSession.fromJson(Map<String, dynamic> json) => AuthSession(
    token: StoredToken.fromJson(json),
    user: UserProfile.fromJson(json['user'] as Map<String, dynamic>),
  );

  final StoredToken token;
  final UserProfile user;
}
