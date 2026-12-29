import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../data/dashboard.dart';

/// Udio sporta u ukupnom broju rezervacija; dužina trake je stvarni procenat.
class SportShares extends StatelessWidget {
  const SportShares({super.key, required this.shares});

  final List<SportShare> shares;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    final textStyle = Theme.of(context).textTheme.bodyLarge
        ?.copyWith(color: colors.textPrimary);
    return Column(
      children: [
        for (final share in shares) ...[
          Row(
            children: [
              Expanded(child: Text(share.sportName, style: textStyle)),
              Text(
                formatPercentage(share.percentage),
                style: textStyle?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          LinearProgressIndicator(
            value: share.percentage / 100,
            minHeight: AppSpacing.sm,
            color: colors.primary,
            backgroundColor: colors.border,
            borderRadius: BorderRadius.circular(AppRadius.chip),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
      ],
    );
  }
}
