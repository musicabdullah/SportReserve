import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../../route_paths.dart';
import 'auth_page_body.dart';

/// Prijava korisnika; odavde se ide na registraciju i reset lozinke.
class LoginPage extends StatelessWidget {
  const LoginPage({super.key, this.notice});

  /// Poruka koja se prikazuje iznad forme (poslije reseta lozinke).
  final String? notice;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final message = notice;
    return Scaffold(
      appBar: AppBar(title: const Text('Prijava')),
      body: AuthPageBody(
        children: [
          const Align(
            alignment: Alignment.centerLeft,
            child: SrLogo(height: AppSpacing.iconLarge),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Dobro došli u SportReserve',
            style: textTheme.headlineSmall?.copyWith(
              color: context.srColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          if (message != null) ...[
            NoticeText(message),
            const SizedBox(height: AppSpacing.lg),
          ],
          const LoginForm(),
          const SizedBox(height: AppSpacing.md),
          TextButton(
            onPressed: () => context.push(forgotPasswordPath),
            child: const Text('Zaboravljena lozinka?'),
          ),
          TextButton(
            onPressed: () => context.push(registerPath),
            child: const Text('Nemate račun? Registrujte se'),
          ),
        ],
      ),
    );
  }
}
