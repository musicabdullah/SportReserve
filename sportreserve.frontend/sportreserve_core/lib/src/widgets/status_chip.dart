import 'package:material_ui/material_ui.dart';

import '../theme/app_spacing.dart';
import '../theme/sr_colors.dart';

enum StatusVariant { success, neutral, warning, danger }

/// Status je uvijek pilula s riječju (npr. "Aktivan", "Otkazana").
class StatusChip extends StatelessWidget {
  const StatusChip({
    super.key,
    required this.label,
    required StatusVariant this.variant,
  }) : color = null;

  /// Pilula u boji statusa rezervacije koju je izabrao administrator: tekst u toj boji na
  /// njenoj svijetloj nijansi.
  const StatusChip.colored({
    super.key,
    required this.label,
    required Color this.color,
  }) : variant = null;

  // Udio boje površine u pozadini pilule: puna boja, bez providnosti.
  static const double _tint = 0.9;

  // Udio boje teksta teme u tekstu pilule: i svjetlije boje palete imaju kontrast od 4,5:1.
  static const double _shade = 0.2;

  final String label;
  final StatusVariant? variant;
  final Color? color;

  /// Pozadina pilule u boji [color].
  static Color tintOf(Color color, Color surface) =>
      Color.lerp(color, surface, _tint)!;

  /// Tekst pilule u boji [color], malo potamnjen prema boji teksta teme.
  static Color shadeOf(Color color, Color textPrimary) =>
      Color.lerp(color, textPrimary, _shade)!;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    final custom = color;
    final (background, foreground) = custom != null
        ? (tintOf(custom, colors.surface), shadeOf(custom, colors.textPrimary))
        : switch (variant!) {
            StatusVariant.success => (
              colors.successContainer,
              colors.onSuccessContainer,
            ),
            StatusVariant.neutral => (
              colors.neutralContainer,
              colors.onNeutralContainer,
            ),
            StatusVariant.warning => (
              colors.warningContainer,
              colors.onWarningContainer,
            ),
            StatusVariant.danger => (
              colors.dangerContainer,
              colors.onDangerContainer,
            ),
          };

    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.chip),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelLarge
              ?.copyWith(color: foreground, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
