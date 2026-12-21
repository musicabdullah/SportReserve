import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../forms/api_form_state.dart';
import '../forms/form_widgets.dart';
import '../forms/sr_text_field.dart';
import '../forms/validators.dart';
import '../theme/app_spacing.dart';
import 'auth_controller.dart';

/// Prijava emailom ili korisničkim imenom, zajednička za obje aplikacije.
///
/// Poslije uspjeha router sam prelazi na početnu stranicu (redirect po stanju prijave).
/// Poruka backenda (pogrešna lozinka, pogrešna aplikacija, deaktiviran račun) se vidi ispod forme.
class LoginForm extends ConsumerStatefulWidget {
  const LoginForm({super.key});

  @override
  ConsumerState<LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends ConsumerState<LoginForm>
    with ApiFormState<LoginForm> {
  final _identifier = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() => submit(
    () => ref
        .read(authControllerProvider.notifier)
        .login(usernameOrEmail: _identifier.text, password: _password.text),
  );

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SrTextField(
              label: 'Email ili korisničko ime',
              hint: 'npr. ime.prezime ili ime@domena.ba',
              controller: _identifier,
              validator: Validators.loginIdentifier,
              forceErrorText: serverError('usernameOrEmail'),
              onChanged: clearServerError,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.username],
            ),
            const SizedBox(height: AppSpacing.lg),
            SrTextField(
              label: 'Lozinka',
              controller: _password,
              obscureText: true,
              validator: Validators.loginPassword,
              forceErrorText: serverError('password'),
              onChanged: clearServerError,
              onSubmitted: (_) => _submit(),
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
            ),
            FormErrorText(apiError?.message),
            const SizedBox(height: AppSpacing.xl),
            SubmitButton(label: 'Prijava', busy: busy, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}
