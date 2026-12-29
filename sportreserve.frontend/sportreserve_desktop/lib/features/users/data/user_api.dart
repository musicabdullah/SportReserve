import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import 'app_user.dart';

/// Akcije administratora nad korisnikom i njegova slika. Lista i detalj idu kroz `ReferenceApi` s
/// resursom [resource], jer imaju isti oblik ruta.
class UserApi {
  const UserApi(this._api);

  static const String resource = 'users';

  final ApiClient _api;

  /// Otkazuje i predstojeće rezervacije; korisnik dobija email.
  Future<AppUserDetails> deactivate(int id) => _action(id, 'deactivate');

  Future<AppUserDetails> activate(int id) => _action(id, 'activate');

  Future<Uint8List> getImage(int id) => _api.getBytes('/$resource/$id/image');

  Future<AppUserDetails> _action(int id, String action) async =>
      AppUserDetails.fromJson(
        await _api.post('/$resource/$id/$action') as Map<String, dynamic>,
      );
}

final userApiProvider = Provider<UserApi>(
  (ref) => UserApi(ref.watch(apiClientProvider)),
);
