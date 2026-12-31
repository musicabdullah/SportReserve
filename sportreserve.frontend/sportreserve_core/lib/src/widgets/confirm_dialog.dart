import 'package:material_ui/material_ui.dart';

import '../theme/app_spacing.dart';
import '../theme/sr_colors.dart';

/// Potvrda nepovratne akcije (brisanje, deaktivacija, otkazivanje).
///
/// Vraća `true` samo kad korisnik pritisne [confirmLabel]; "Odustani", "X" i klik van dijaloga
/// vraćaju `false`. [destructive] boji dugme potvrde u `danger`, a [content] stoji ispod poruke
/// (npr. izbor razloga).
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
  Widget? content,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) {
      final colors = context.srColors;
      return AlertDialog(
        backgroundColor: colors.surface,
        surfaceTintColor: colors.surface,
        title: Row(
          children: [
            Expanded(child: Text(title)),
            IconButton(
              tooltip: 'Zatvori',
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.of(context).pop(false),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
          child: content == null
              ? Text(message)
              : SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(message),
                      const SizedBox(height: AppSpacing.lg),
                      content,
                    ],
                  ),
                ),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Odustani'),
          ),
          FilledButton(
            // Hover je tamnija crvena, a ne teal iz teme dugmeta.
            style: destructive
                ? FilledButton.styleFrom(
                    backgroundColor: colors.danger,
                    foregroundColor: colors.onPrimary,
                  ).copyWith(
                    overlayColor: WidgetStatePropertyAll(
                      colors.onDangerContainer,
                    ),
                  )
                : null,
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      );
    },
  );
  return confirmed ?? false;
}
