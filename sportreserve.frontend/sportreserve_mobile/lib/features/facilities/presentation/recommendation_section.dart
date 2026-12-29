import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../data/recommendation.dart';

/// "Preporučeno za tebe" iznad liste objekata. Bez preporuka se ne prikazuje.
class RecommendationSection extends ConsumerWidget {
  const RecommendationSection({super.key, required this.onOpen});

  final ValueChanged<int> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recommendations = ref.watch(recommendationsProvider);
    return recommendations.when(
      // Dok se preporuke osvježavaju, ostaju prethodne.
      skipLoadingOnReload: true,
      loading: () => const SizedBox.shrink(),
      error: (error, _) => _SectionError(
        message: error is ApiException
            ? error.message
            : 'Preporuke se trenutno ne mogu učitati.',
        // Stara greška stoji dok novi zahtjev traje, pa je dugme tada isključeno.
        onRetry: recommendations.isLoading
            ? null
            : () => ref.invalidate(recommendationsProvider),
      ),
      data: (items) =>
          items.isEmpty ? const SizedBox.shrink() : _buildCards(items),
    );
  }

  Widget _buildCards(List<Recommendation> recommendations) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle(),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          // Kartice su visoke kao najviša među njima, i kad je tekst na telefonu uvećan.
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.md,
              children: [
                for (final recommendation in recommendations)
                  RecommendationCard(
                    recommendation: recommendation,
                    onTap: () => onOpen(recommendation.facility.id),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
      ],
    );
  }
}

/// Preporučen objekat s razlozima.
class RecommendationCard extends StatelessWidget {
  const RecommendationCard({
    super.key,
    required this.recommendation,
    required this.onTap,
  });

  // Uža od ekrana, da se vidi početak sljedeće kartice.
  static const double _width = 280;

  final Recommendation recommendation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    final textTheme = Theme.of(context).textTheme;
    final facility = recommendation.facility;
    return SizedBox(
      width: _width,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          overlayColor: WidgetStatePropertyAll(colors.background),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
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
                  '${facility.cityName} · ${facility.sports.join(', ')}',
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                for (final reason in recommendation.reasons) _Reason(reason),
                const Spacer(),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'od ${PriceText.format(facility.minPrice)} / termin',
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Reason extends StatelessWidget {
  const _Reason(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.check_circle_outline,
            size: AppSpacing.lg,
            color: colors.onSuccessContainer,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colors.onSuccessContainer,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.lg,
      AppSpacing.md,
      AppSpacing.lg,
      AppSpacing.sm,
    ),
    child: Text(
      'Preporučeno za tebe',
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
        color: context.srColors.textPrimary,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

/// Greška zauzima samo sekciju; lista objekata ispod nje radi dalje.
class _SectionError extends StatelessWidget {
  const _SectionError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const _SectionTitle(),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        child: Row(
          children: [
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: context.srColors.textSecondary),
              ),
            ),
            TextButton(onPressed: onRetry, child: const Text('Pokušaj ponovo')),
          ],
        ),
      ),
    ],
  );
}
