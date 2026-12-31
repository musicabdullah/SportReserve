import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'auth_session.dart';

/// Gdje se token čuva između pokretanja aplikacije.
abstract class SessionStorage {
  Future<StoredToken?> read();
  Future<void> write(StoredToken token);
  Future<void> clear();
}

/// Token u sigurnom skladištu platforme (Android Keystore, Windows DPAPI).
class SecureSessionStorage implements SessionStorage {
  const SecureSessionStorage([this._storage = const FlutterSecureStorage()]);

  static const String _key = 'sportreserve.session';

  final FlutterSecureStorage _storage;

  @override
  Future<StoredToken?> read() async {
    final value = await _storage.read(key: _key);
    if (value == null) return null;
    try {
      return StoredToken.fromJson(jsonDecode(value) as Map<String, dynamic>);
    } on Object {
      // Oštećen zapis se tretira kao da sesije nema.
      await clear();
      return null;
    }
  }

  @override
  Future<void> write(StoredToken token) =>
      _storage.write(key: _key, value: jsonEncode(token.toJson()));

  @override
  Future<void> clear() => _storage.delete(key: _key);
}

final sessionStorageProvider = Provider<SessionStorage>(
  (ref) => const SecureSessionStorage(),
);
