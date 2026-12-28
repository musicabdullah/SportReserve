import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../data/profile_api.dart';

/// Promjena lozinke uz potvrdu trenutne.
class ChangePasswordPage extends ConsumerStatefulWidget {
  const ChangePasswordPage({super.key});

  @override
  ConsumerState<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends ConsumerState<ChangePasswordPage>
    with ApiFormState<ChangePasswordPage> {
  final _current = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();

  @override
  void dispose() {
    for (final controller in [_current, _password, _confirmPassword]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final messenger = ScaffoldMessenger.of(context);
    final changed = await submit(
      () => ref
          .read(profileApiProvider)
          .changePassword(
            currentPassword: _current.text,
            newPassword: _password.text,
            confirmPassword: _confirmPassword.text,
          ),
    );
    if (!changed || !mounted) return;
    messenger.showSnackBar(
      const SnackBar(content: Text('Lozinka je promijenjena.')),
    );
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: AppSpacing.lg);
    return Scaffold(
      appBar: AppBar(title: const Text('Promjena lozinke')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Form(
          key: formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SrTextField(
                  label: 'Trenutna lozinka',
                  controller: _current,
                  obscureText: true,
                  validator: Validators.currentPassword,
                  forceErrorText: serverError('currentPassword'),
                  onChanged: clearServerError,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.password],
                ),
                gap,
                SrTextField(
                  label: 'Nova lozinka',
                  helper:
                      'Najmanje 8 znakova, bar jedno slovo i bar jedan broj.',
                  controller: _password,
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
                  validator: Validators.confirmPassword(() => _password.text),
                  forceErrorText: serverError('confirmPassword'),
                  onChanged: clearServerError,
                  onSubmitted: (_) => _submit(),
                  textInputAction: TextInputAction.done,
                ),
                FormErrorText(apiError?.message),
                const SizedBox(height: AppSpacing.xl),
                SubmitButton(
                  label: 'Promijeni lozinku',
                  busy: busy,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
