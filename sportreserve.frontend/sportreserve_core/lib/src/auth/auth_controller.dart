import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../api/api_client.dart';
import '../api/api_exception.dart';
import '../config/app_config.dart';
import 'auth_session.dart';
import 'session_storage.dart';
import 'user_profile.dart';

/// Aplikacija koja se prijavljuje; backend pušta Administratora samo na desktop,
/// a Korisnika samo na mobilnu.
enum ClientApp {
  mobile('Mobile'),
  desktop('Desktop');

  const ClientApp(this.apiValue);

  final String apiValue;
}

/// Postavlja ga `main.dart` svake aplikacije kroz `ProviderScope(overrides: ...)`.
final clientAppProvider = Provider<ClientApp>(
  (ref) => throw StateError('clientAppProvider se postavlja u main.dart.'),
);

/// Token koji [ApiClient] šalje uz zahtjeve. Mijenja ga samo [AuthController].
class CurrentToken {
  String? value;
}

final currentTokenProvider = Provider<CurrentToken>((ref) => CurrentToken());

/// HTTP veza ispod [ApiClient]; testovi je zamjenjuju s `MockClient`.
final httpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

final apiClientProvider = Provider<ApiClient>((ref) {
  final currentToken = ref.watch(currentTokenProvider);
  return ApiClient(
    AppConfig.apiBaseUrl,
    client: ref.watch(httpClientProvider),
    tokenProvider: () => currentToken.value,
    onUnauthorized: () => ref.read(authControllerProvider.notifier).expire(),
  );
});

/// Stanje prijave: `null` je neprijavljen korisnik.
///
/// Pri startu čita sačuvan token i provjerava ga s `GET /users/me`, pa istekao,
/// opozvan token ili deaktiviran račun vode na prijavu. Kad server nije dostupan,
/// stanje je greška, a token ostaje sačuvan za ponovni pokušaj.
class AuthController extends AsyncNotifier<AuthSession?> {
  @override
  Future<AuthSession?> build() async {
    final storage = ref.read(sessionStorageProvider);
    final stored = await storage.read();
    if (stored == null) return null;
    if (stored.isExpired) {
      await storage.clear();
      return null;
    }

    final currentToken = ref.read(currentTokenProvider)..value = stored.token;
    try {
      final json = await ref.read(apiClientProvider).get('/users/me');
      return AuthSession(
        token: stored,
        user: UserProfile.fromJson(json as Map<String, dynamic>),
      );
    } on ApiException catch (e) {
      if (e.statusCode != HttpStatus.unauthorized) rethrow;
      currentToken.value = null;
      await storage.clear();
      return null;
    }
  }

  /// Baca [ApiException] s porukom backenda kad prijava ne uspije; stanje se tada ne mijenja.
  Future<void> login({
    required String usernameOrEmail,
    required String password,
  }) async {
    final json = await ref
        .read(apiClientProvider)
        .post(
          '/auth/login',
          body: {
            'usernameOrEmail': usernameOrEmail,
            'password': password,
            'clientApp': ref.read(clientAppProvider).apiValue,
          },
        );
    await _start(AuthSession.fromJson(json as Map<String, dynamic>));
  }

  /// Registracija odmah prijavljuje novog korisnika.
  Future<void> register({
    required String firstName,
    required String lastName,
    required String username,
    required String email,
    required String phone,
    required String password,
    required String confirmPassword,
  }) async {
    final json = await ref
        .read(apiClientProvider)
        .post(
          '/auth/register',
          body: {
            'firstName': firstName,
            'lastName': lastName,
            'username': username,
            'email': email,
            'phone': phone,
            'password': password,
            'confirmPassword': confirmPassword,
          },
        );
    await _start(AuthSession.fromJson(json as Map<String, dynamic>));
  }

  /// Svjež profil prijavljenog korisnika, poslije izmjene ili ponovnog čitanja.
  ///
  /// Odgovor koji stigne poslije odjave ili prijave drugog korisnika se odbacuje.
  void updateUser(UserProfile user) {
    final session = state.value;
    if (session == null || session.user.username != user.username) return;
    state = AsyncData(AuthSession(token: session.token, user: user));
  }

  /// Opoziva token na serveru, pa briše lokalnu sesiju i kad server ne odgovori.
  Future<void> logout() async {
    if (state.value == null) return;
    try {
      await ref.read(apiClientProvider).post('/auth/logout');
    } on ApiException {
      // Lokalna odjava ide i bez servera; token tada sam istekne.
    }
    await _end();
  }

  /// Server je odbio token (401): samo lokalna odjava, bez poziva API-ja.
  Future<void> expire() async {
    if (state.value == null) return;
    await _end();
  }

  Future<void> _start(AuthSession session) async {
    await ref.read(sessionStorageProvider).write(session.token);
    ref.read(currentTokenProvider).value = session.token.token;
    state = AsyncData(session);
  }

  // Stanje se mijenja prije čekanja na storage, da drugi istovremeni 401 vidi odjavu.
  Future<void> _end() async {
    ref.read(currentTokenProvider).value = null;
    state = const AsyncData(null);
    await ref.read(sessionStorageProvider).clear();
  }
}

final authControllerProvider =
    AsyncNotifierProvider<AuthController, AuthSession?>(
      AuthController.new,
      // Neuspio start se ponavlja samo na zahtjev korisnika ("Pokušaj ponovo").
      retry: (retryCount, error) => null,
    );
