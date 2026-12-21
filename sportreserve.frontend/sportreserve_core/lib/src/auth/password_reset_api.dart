import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import 'auth_controller.dart';

/// Reset lozinke kodom iz emaila. Ne mijenja sesiju: poslije reseta korisnik se prijavljuje.
class PasswordResetApi {
  const PasswordResetApi(this._api);

  final ApiClient _api;

  /// Vraća neutralnu poruku backenda (ista je i kad račun ne postoji).
  Future<String> requestCode(String email) async => _message(
    await _api.post('/auth/forgot-password', body: {'email': email}),
  );

  Future<String> resetPassword({
    required String email,
    required String code,
    required String newPassword,
    required String confirmPassword,
  }) async => _message(
    await _api.post(
      '/auth/reset-password',
      body: {
        'email': email,
        'code': code,
        'newPassword': newPassword,
        'confirmPassword': confirmPassword,
      },
    ),
  );

  // Backend MessageResponse: {"message": "..."}.
  static String _message(Object? json) =>
      (json as Map<String, dynamic>)['message'] as String;
}

final passwordResetApiProvider = Provider<PasswordResetApi>(
  (ref) => PasswordResetApi(ref.watch(apiClientProvider)),
);
