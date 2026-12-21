import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../../route_paths.dart';
import 'auth_page_body.dart';

/// Reset lozinke u dva koraka: email → kod iz emaila i nova lozinka.
/// Uspjeh vraća na prijavu s porukom backenda.
class ForgotPasswordPage extends ConsumerStatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  ConsumerState<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends ConsumerState<ForgotPasswordPage>
    with ApiFormState<ForgotPasswordPage> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirmPassword = TextEditingController();

  /// Poruka backenda poslije slanja koda; dok je `null`, ekran je na prvom koraku.
  String? _codeNotice;
  int _secondsLeft = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    for (final controller in [_email, _code, _newPassword, _confirmPassword]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _requestCode({bool validate = true}) => submit(() async {
    final message = await ref
        .read(passwordResetApiProvider)
        .requestCode(_email.text);
    if (!mounted) return;
    setState(() => _codeNotice = message);
    _startCountdown();
  }, validate: validate);

  void _startCountdown() {
    _timer?.cancel();
    setState(() => _secondsLeft = PasswordResetRules.newCodeDelaySeconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => _secondsLeft--);
      if (_secondsLeft <= 0) timer.cancel();
    });
  }

  /// Vraća na prvi korak da korisnik ispravi email. Odbrojavanje teče dalje, jer
  /// backend novi kod ionako šalje tek poslije isteka.
  void _changeEmail() => setState(() {
    _codeNotice = null;
    apiError = null;
  });

  Future<void> _resetPassword() => submit(() async {
    final message = await ref
        .read(passwordResetApiProvider)
        .resetPassword(
          email: _email.text,
          code: _code.text,
          newPassword: _newPassword.text,
          confirmPassword: _confirmPassword.text,
        );
    if (mounted) context.go(loginPath, extra: message);
  });

  @override
  Widget build(BuildContext context) {
    final notice = _codeNotice;
    final codeSent = notice != null;
    const gap = SizedBox(height: AppSpacing.lg);

    return Scaffold(
      appBar: AppBar(title: const Text('Zaboravljena lozinka')),
      body: AuthPageBody(
        children: [
          if (codeSent) ...[
            NoticeText(notice),
            gap,
          ] else ...[
            Text(
              'Unesite email računa. Poslat ćemo vam šestocifreni kod za novu lozinku.',
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: context.srColors.textSecondary),
            ),
            gap,
          ],
          Form(
            key: formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SrTextField(
                  label: 'Email',
                  hint: 'ime@domena.ba',
                  controller: _email,
                  enabled: !codeSent,
                  helper: codeSent
                      ? 'Kod je poslan na ovaj email. Pogrešan email '
                            'ispravite dugmetom "Promijeni email".'
                      : null,
                  validator: Validators.email,
                  forceErrorText: serverError('email'),
                  onChanged: clearServerError,
                  onSubmitted: codeSent ? null : (_) => _requestCode(),
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.email],
                ),
                if (codeSent) ...[
                  gap,
                  OtpField(
                    controller: _code,
                    forceErrorText: serverError('code'),
                    onChanged: clearServerError,
                  ),
                  gap,
                  SrTextField(
                    label: 'Nova lozinka',
                    helper:
                        'Najmanje 8 znakova, bar jedno slovo i bar jedan broj.',
                    controller: _newPassword,
                    obscureText: true,
                    validator: Validators.newPassword,
                    forceErrorText: serverError('newPassword'),
                    onChanged: clearServerError,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.newPassword],
                  ),
                  gap,
                  SrTextField(
                    label: 'Potvrda lozinke',
                    controller: _confirmPassword,
                    obscureText: true,
                    validator: Validators.confirmPassword(
                      () => _newPassword.text,
                    ),
                    forceErrorText: serverError('confirmPassword'),
                    onChanged: clearServerError,
                    onSubmitted: (_) => _resetPassword(),
                    textInputAction: TextInputAction.done,
                  ),
                ],
                FormErrorText(apiError?.message),
                const SizedBox(height: AppSpacing.xl),
                if (codeSent) ...[
                  SubmitButton(
                    label: 'Promijeni lozinku',
                    busy: busy,
                    onPressed: _resetPassword,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextButton(
                    onPressed: _secondsLeft > 0 || busy
                        ? null
                        : () => _requestCode(validate: false),
                    child: const Text('Pošalji novi kod'),
                  ),
                  TextButton(
                    onPressed: busy ? null : _changeEmail,
                    child: const Text('Promijeni email'),
                  ),
                ] else
                  SubmitButton(
                    label: 'Pošalji kod',
                    busy: busy,
                    onPressed: _secondsLeft > 0 ? null : _requestCode,
                  ),
                if (_secondsLeft > 0)
                  Text(
                    'Novi kod možete zatražiti za $_secondsLeft s.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: context.srColors.textSecondary),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
