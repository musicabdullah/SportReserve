import 'package:material_ui/material_ui.dart';

import '../theme/app_spacing.dart';
import '../theme/sr_colors.dart';

enum StatusVariant { success, neutral, warning, danger }

/// Status je uvijek pilula s riječju (npr. "Aktivan", "Otkazana").
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.label, required this.variant});

  final String label;
  final StatusVariant variant;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    final (background, foreground) = switch (variant) {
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
