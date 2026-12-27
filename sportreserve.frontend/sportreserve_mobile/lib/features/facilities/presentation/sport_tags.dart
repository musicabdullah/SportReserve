import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

/// Sportovi objekta kao male oznake, na kartici i na detaljima.
class SportTags extends StatelessWidget {
  const SportTags(this.sports, {super.key});

  final List<String> sports;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      children: [
        for (final sport in sports)
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.successContainer,
              borderRadius: BorderRadius.circular(AppRadius.button),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              child: Text(
                sport,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: colors.onSuccessContainer,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
