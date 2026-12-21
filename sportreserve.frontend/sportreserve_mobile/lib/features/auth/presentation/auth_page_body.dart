import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

/// Sadržaj ekrana prijave, registracije i reseta: forma ograničene širine koja se skroluje.
class AuthPageBody extends StatelessWidget {
  const AuthPageBody({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSpacing.formMaxWidth,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      ),
    );
  }
}

/// Obavještenje iznad forme (npr. poruka backenda poslije slanja koda ili reseta lozinke).
class NoticeText extends StatelessWidget {
  const NoticeText(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.successContainer,
        borderRadius: BorderRadius.circular(AppRadius.button),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.check_circle_outline, color: colors.onSuccessContainer),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: colors.onSuccessContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
