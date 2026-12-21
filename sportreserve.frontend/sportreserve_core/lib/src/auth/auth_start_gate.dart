import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../api/api_client.dart';
import '../api/api_exception.dart';
import '../localization/app_localization.dart';
import '../theme/app_theme.dart';
import '../widgets/error_state.dart';
import 'auth_controller.dart';

/// Prvi ekran aplikacije: dok se sačuvana sesija provjerava pokazuje indikator, a kad
/// server nije dostupan grešku s ponovnim pokušajem. Tek tada gradi [child] (aplikaciju s
/// routerom), pa router uvijek zna je li korisnik prijavljen.
class AuthStartGate extends ConsumerWidget {
  const AuthStartGate({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    if (auth.hasValue) return child;

    final error = auth.error;
    return MaterialApp(
      title: title,
      theme: AppTheme.light(),
      locale: appLocale,
      supportedLocales: const [appLocale],
      localizationsDelegates: appLocalizationsDelegates,
      home: Scaffold(
        body: auth.isLoading || error == null
            ? const Center(child: CircularProgressIndicator())
            : ErrorState(
                message: error is ApiException
                    ? error.message
                    : ApiClient.unexpectedErrorMessage,
                onRetry: () => ref.invalidate(authControllerProvider),
              ),
      ),
    );
  }
}
