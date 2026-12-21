import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import 'auth_page_body.dart';

/// Registracija korisnika. Poslije uspjeha korisnik je odmah prijavljen i router otvara Objekte.
class RegisterPage extends ConsumerStatefulWidget {
  const RegisterPage({super.key});

  @override
  ConsumerState<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends ConsumerState<RegisterPage>
    with ApiFormState<RegisterPage> {
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();

  @override
  void dispose() {
    for (final controller in [
      _firstName,
      _lastName,
      _username,
      _email,
      _phone,
      _password,
      _confirmPassword,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    // Poruka ostaje vidljiva i kad router zamijeni ovaj ekran početnim.
    final messenger = ScaffoldMessenger.of(context);
    final firstName = _firstName.text;
    final created = await submit(
      () => ref
          .read(authControllerProvider.notifier)
          .register(
            firstName: firstName,
            lastName: _lastName.text,
            username: _username.text,
            email: _email.text,
            phone: _phone.text,
            password: _password.text,
            confirmPassword: _confirmPassword.text,
          ),
    );
    if (created) {
      messenger.showSnackBar(
        SnackBar(content: Text('Dobro došli, $firstName! Račun je kreiran.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: AppSpacing.lg);
    return Scaffold(
      appBar: AppBar(title: const Text('Registracija')),
      body: AuthPageBody(
        children: [
          Form(
            key: formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SrTextField(
                    label: 'Ime',
                    controller: _firstName,
                    validator: Validators.firstName,
                    forceErrorText: serverError('firstName'),
                    onChanged: clearServerError,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.givenName],
                  ),
                  gap,
                  SrTextField(
                    label: 'Prezime',
                    controller: _lastName,
                    validator: Validators.lastName,
                    forceErrorText: serverError('lastName'),
                    onChanged: clearServerError,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.familyName],
                  ),
                  gap,
                  SrTextField(
                    label: 'Korisničko ime',
                    hint: 'npr. ime.prezime',
                    helper: '3 do 50 znakova: slova (a–z), brojevi, tačka, crtica ili donja crta.',
                    controller: _username,
                    validator: Validators.username,
                    forceErrorText: serverError('username'),
                    onChanged: clearServerError,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.newUsername],
                  ),
                  gap,
                  SrTextField(
                    label: 'Email',
                    hint: 'ime@domena.ba',
                    controller: _email,
                    validator: Validators.email,
                    forceErrorText: serverError('email'),
                    onChanged: clearServerError,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.email],
                  ),
                  gap,
                  SrTextField(
                    label: 'Telefon',
                    hint: '061 123 456',
                    helper:
                        '8 do 15 cifara, razmaci i + na početku su dozvoljeni.',
                    controller: _phone,
                    validator: Validators.phone,
                    forceErrorText: serverError('phone'),
                    onChanged: clearServerError,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.telephoneNumber],
                  ),
                  gap,
                  SrTextField(
                    label: 'Lozinka',
                    helper:
                        'Najmanje 8 znakova, bar jedno slovo i bar jedan broj.',
                    controller: _password,
                    obscureText: true,
                    validator: Validators.password,
                    forceErrorText: serverError('password'),
                    onChanged: clearServerError,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.newPassword],
                  ),
                  gap,
                  SrTextField(
                    label: 'Potvrda lozinke',
                    controller: _confirmPassword,
                    obscureText: true,
                    validator: Validators.confirmPassword(() => _password.text),
                    forceErrorText: serverError('confirmPassword'),
                    onChanged: clearServerError,
                    onSubmitted: (_) => _submit(),
                    textInputAction: TextInputAction.done,
                  ),
                  FormErrorText(apiError?.message),
                  const SizedBox(height: AppSpacing.xl),
                  SubmitButton(
                    label: 'Registruj se',
                    busy: busy,
                    onPressed: _submit,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
