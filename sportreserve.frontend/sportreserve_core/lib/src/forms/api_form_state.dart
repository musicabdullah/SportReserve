import 'package:material_ui/material_ui.dart';

import '../api/api_exception.dart';

/// Zajedničko stanje forme koja šalje podatke API-ju: ključ forme, zauzetost i greška servera.
///
/// Ekran zove [submit]; greške po polju čita sa [serverError] (`forceErrorText`), a opštu
/// poruku iz [apiError] prikazuje `FormErrorText`. Ovo je jedino mjesto gdje forme hvataju
/// [ApiException].
mixin ApiFormState<T extends StatefulWidget> on State<T> {
  final GlobalKey<FormState> formKey = GlobalKey<FormState>();

  /// Zahtjev je u toku; dugme za slanje je tada onemogućeno.
  bool busy = false;

  /// Greška posljednjeg slanja, ili `null`.
  ApiException? apiError;

  /// Greška servera za polje (camelCase ključ kao u backend `ErrorResponse`).
  String? serverError(String field) => apiError?.fieldError(field);

  /// Za `onChanged` polja: greška servera nestaje čim korisnik ispravlja unos.
  void clearServerError([String? _]) {
    if (apiError != null) setState(() => apiError = null);
  }

  /// Validira formu i izvršava [action]. Vraća `true` kad je akcija uspjela.
  ///
  /// [validate] je `false` za sporedne akcije koje ne šalju polja forme (npr. novi kod).
  Future<bool> submit(
    Future<void> Function() action, {
    bool validate = true,
  }) async {
    if (busy) return false;
    if (validate && !(formKey.currentState?.validate() ?? false)) return false;

    setState(() {
      busy = true;
      apiError = null;
    });
    try {
      await action();
      return true;
    } on ApiException catch (e) {
      if (mounted) setState(() => apiError = e);
      return false;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
}
