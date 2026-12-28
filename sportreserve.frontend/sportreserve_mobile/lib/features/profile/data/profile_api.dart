import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../../api_date.dart';
import 'user_activity.dart';

/// Profil, slika, lozinka i historija aktivnosti prijavljenog korisnika.
class ProfileApi {
  const ProfileApi(this._api);

  /// `ProfileImageRules.MaxSizeBytes` na backendu.
  static const int maxImageBytes = 2 * 1024 * 1024;

  final ApiClient _api;

  Future<UserProfile> getProfile() async =>
      _profile(await _api.get('/users/me'));

  Future<UserProfile> updateProfile({
    required String firstName,
    required String lastName,
    required String phone,
    required int? cityId,
  }) async => _profile(
    await _api.put(
      '/users/me',
      body: {
        'firstName': firstName,
        'lastName': lastName,
        'phone': phone,
        'cityId': cityId,
      },
    ),
  );

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
    required String confirmPassword,
  }) => _api.put(
    '/users/me/password',
    body: {
      'currentPassword': currentPassword,
      'newPassword': newPassword,
      'confirmPassword': confirmPassword,
    },
  );

  Future<Uint8List> getImage() => _api.getBytes('/users/me/image');

  /// Galerija sliku uvijek vrati kao JPEG ili PNG, a tip konačno provjerava backend.
  Future<void> uploadImage(Uint8List bytes) {
    final isPng = bytes.isNotEmpty && bytes.first == 0x89;
    return _api.putFile(
      '/users/me/image',
      field: 'image',
      bytes: bytes,
      filename: isPng ? 'profil.png' : 'profil.jpg',
      contentType: isPng ? 'image/png' : 'image/jpeg',
    );
  }

  /// Obje granice perioda su uključene; bez njih je cijela historija.
  Future<UserActivityPage> getActivity({
    required int page,
    required int pageSize,
    DateTime? from,
    DateTime? to,
  }) async {
    final json = await _api.get(
      '/users/me/activity',
      query: {
        'page': '$page',
        'pageSize': '$pageSize',
        if (from != null) 'dateFrom': apiDate(from),
        if (to != null) 'dateTo': apiDate(to),
      },
    ) as Map<String, dynamic>;
    return (
      activities: PagedResult.fromJson(
        json['activities'] as Map<String, dynamic>,
        UserActivity.fromJson,
      ),
      summary: UserActivitySummary.fromJson(
        json['summary'] as Map<String, dynamic>,
      ),
    );
  }

  static UserProfile _profile(Object? json) =>
      UserProfile.fromJson(json as Map<String, dynamic>);
}

final profileApiProvider = Provider<ProfileApi>(
  (ref) => ProfileApi(ref.watch(apiClientProvider)),
);

/// Galerija uređaja; testovi je zamjenjuju.
final imagePickerProvider = Provider<ImagePicker>((ref) => ImagePicker());
