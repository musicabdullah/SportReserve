import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../data/public_facility.dart';
import 'sport_tags.dart';

/// Kartica objekta na početnom ekranu (mockup 05).
class FacilityCard extends StatelessWidget {
  const FacilityCard({super.key, required this.facility, required this.onTap});

  final PublicFacility facility;
  final VoidCallback onTap;

  /// "1 teren", "3 terena", "11 terena", "21 teren".
  static String courtCountLabel(int count) =>
      count % 10 == 1 && count % 100 != 11 ? '$count teren' : '$count terena';

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    final textTheme = Theme.of(context).textTheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        overlayColor: WidgetStatePropertyAll(colors.background),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Initials(facility),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      facility.name,
                      style: textTheme.titleMedium?.copyWith(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${facility.cityName} · ${facility.address}',
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SportTags(facility.sports),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        Text(
                          courtCountLabel(facility.courtCount),
                          style: textTheme.bodyMedium?.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'od ${PriceText.format(facility.minPrice)} / termin',
                            textAlign: TextAlign.end,
                            style: textTheme.bodyMedium?.copyWith(
                              color: colors.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kvadrat s inicijalima: prva slova prve dvije riječi naziva, u boji koja zavisi od objekta.
class _Initials extends StatelessWidget {
  const _Initials(this.facility);

  static const double _size = 64;

  final PublicFacility facility;

  @override
  Widget build(BuildContext context) {
    const palette = StatusColors.palette;
    final initials = facility.name
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .map((word) => word.characters.first.toUpperCase())
        .join();
    return Container(
      width: _size,
      height: _size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: palette[facility.id % palette.length],
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Text(
        initials,
        style: Theme.of(context).textTheme.titleLarge?.copyWith(
          color: context.srColors.onPrimary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
