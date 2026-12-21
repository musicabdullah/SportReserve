import 'package:material_ui/material_ui.dart';

import '../theme/app_spacing.dart';
import '../theme/sr_colors.dart';

/// Labela iznad polja: velikim slovima, siva, kao na mockupima.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: Theme.of(context).textTheme.labelMedium?.copyWith(
        color: context.srColors.textSecondary,
        fontWeight: FontWeight.w700,
        letterSpacing: AppSpacing.labelLetterSpacing,
      ),
    );
  }
}
