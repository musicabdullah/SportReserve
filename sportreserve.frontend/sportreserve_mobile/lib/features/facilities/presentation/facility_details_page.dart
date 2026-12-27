import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../../route_paths.dart';
import '../data/facility_api.dart';
import '../data/public_facility.dart';
import 'sport_tags.dart';

/// Detalji objekta s listom terena (mockup 06). Teren i dugme na dnu vode na slobodne termine.
class FacilityDetailsPage extends ConsumerStatefulWidget {
  const FacilityDetailsPage({super.key, required this.facilityId});

  final int facilityId;

  @override
  ConsumerState<FacilityDetailsPage> createState() =>
      _FacilityDetailsPageState();
}

class _FacilityDetailsPageState extends ConsumerState<FacilityDetailsPage> {
  PublicFacilityDetails? _facility;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final facility = await ref
          .read(facilityApiProvider)
          .getDetails(widget.facilityId);
      if (!mounted) return;
      setState(() => _facility = facility);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }

  void _openSlots({int? courtId}) =>
      context.push(facilitySlotsPath(widget.facilityId, courtId: courtId));

  @override
  Widget build(BuildContext context) {
    final facility = _facility;
    final error = _error;
    return Scaffold(
      appBar: AppBar(title: const Text('Detalji objekta')),
      body: facility != null
          ? _buildDetails(facility)
          : error != null
          ? ErrorState(message: error, onRetry: _load)
          : const Center(child: CircularProgressIndicator()),
    );
  }

  Widget _buildDetails(PublicFacilityDetails facility) {
    return ListView(
      children: [
        _Banner(facility),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _InfoCard(facility),
                const SizedBox(height: AppSpacing.lg),
                const FieldLabel('Sportovi'),
                const SizedBox(height: AppSpacing.sm),
                SportTags(facility.sports),
                const SizedBox(height: AppSpacing.lg),
                FieldLabel('Tereni (${facility.courts.length})'),
                const SizedBox(height: AppSpacing.sm),
                for (final court in facility.courts) ...[
                  _CourtCard(
                    court: court,
                    onTap: () => _openSlots(courtId: court.id),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                FilledButton(
                  onPressed: _openSlots,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(AppSpacing.buttonHeight),
                  ),
                  child: const Text('Pogledaj slobodne termine'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner(this.facility);

  final PublicFacilityDetails facility;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colors.primaryHover, colors.primary],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.xxl,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              facility.name,
              style: textTheme.headlineSmall?.copyWith(
                color: colors.onPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              '${facility.cityName} · ${facility.address}',
              style: textTheme.bodyLarge?.copyWith(color: colors.onPrimary),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard(this.facility);

  final PublicFacilityDetails facility;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    final textTheme = Theme.of(context).textTheme;
    final description = facility.description;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _InfoRow(
              icon: Icons.schedule,
              label: 'Radno vrijeme',
              value: facility.workingHours,
            ),
            const Divider(height: AppSpacing.xl),
            _InfoRow(
              icon: Icons.phone_outlined,
              label: 'Kontakt',
              value: facility.phone,
            ),
            if (description != null && description.isNotEmpty) ...[
              const Divider(height: AppSpacing.xl),
              Text(
                'Opis',
                style: textTheme.bodyLarge?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                description,
                style: textTheme.bodyMedium?.copyWith(
                  color: colors.textPrimary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: colors.textSecondary),
        const SizedBox(width: AppSpacing.sm),
        Text(
          label,
          style: textTheme.bodyLarge?.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(width: AppSpacing.lg),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: textTheme.bodyLarge?.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _CourtCard extends StatelessWidget {
  const _CourtCard({required this.court, required this.onTap});

  final PublicCourt court;
  final VoidCallback onTap;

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
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${court.name} · ${court.sportName}',
                      style: textTheme.titleMedium?.copyWith(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${court.surfaceTypeName} · do ${court.capacity} igrača · '
                      '${court.slotDurationMinutes} min',
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              PriceText(
                court.price,
                style: textTheme.titleMedium?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
