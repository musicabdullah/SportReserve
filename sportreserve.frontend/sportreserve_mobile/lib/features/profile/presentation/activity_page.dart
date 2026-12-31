import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../../route_paths.dart';
import '../../../widgets/paged_scroll_state.dart';
import '../../reservations/data/my_reservations_changes.dart';
import '../data/profile_api.dart';
import '../data/user_activity.dart';
import 'activity_card.dart';

/// Historija aktivnosti: događaji rezervacija od najnovijeg, filter perioda i sažetak perioda.
class ActivityPage extends ConsumerStatefulWidget {
  const ActivityPage({super.key});

  @override
  ConsumerState<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends ConsumerState<ActivityPage>
    with PagedScrollState<ActivityPage, UserActivity> {
  /// `null` je cijela historija.
  DateTimeRange? _period;
  UserActivitySummary? _summary;

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  Future<PagedResult<UserActivity>> fetchPage(int page, int pageSize) async {
    final period = _period;
    final result = await ref
        .read(profileApiProvider)
        .getActivity(
          page: page,
          pageSize: pageSize,
          from: period?.start,
          to: period?.end,
        );
    // Listu zastarjelog odgovora odbacuje mixin, a sažetak se odbacuje ovdje.
    if (period == _period) _summary = result.summary;
    return result.activities;
  }

  Future<void> _pickPeriod() async {
    // Prije registracije nema događaja.
    final today = DateUtils.dateOnly(DateTime.now());
    final registeredAt = ref
        .read(authControllerProvider)
        .value
        ?.user
        .registeredAt;
    final registered = DateUtils.dateOnly((registeredAt ?? today).toLocal());
    final period = await showDateRangePicker(
      context: context,
      firstDate: registered.isAfter(today) ? today : registered,
      lastDate: today,
      initialDateRange: _period,
    );
    if (period != null && mounted) _setPeriod(period);
  }

  void _setPeriod(DateTimeRange? period) {
    if (period == _period) return;
    _period = period;
    _summary = null;
    reload();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(myReservationsChangesProvider, (_, change) {
      // Otkazivanje s detalja rezervacije je novi događaj.
      if (change.version > 0) reload();
    });
    final summary = _summary;
    return Scaffold(
      appBar: AppBar(title: const Text('Historija aktivnosti')),
      body: RefreshIndicator(
        onRefresh: reload,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.md,
                  children: [
                    _buildPeriod(),
                    if (summary != null) _SummaryCard(summary),
                  ],
                ),
              ),
            ),
            _buildList(),
          ],
        ),
      ),
    );
  }

  Widget _buildPeriod() {
    final period = _period;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        const FieldLabel('Period'),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _pickPeriod,
                icon: const Icon(Icons.date_range),
                label: Text(
                  period == null
                      ? 'Cijela historija'
                      : '${DateFormatter.date(period.start)} – '
                            '${DateFormatter.date(period.end)}',
                ),
              ),
            ),
            if (period != null)
              IconButton(
                tooltip: 'Prikaži cijelu historiju',
                onPressed: () => _setPeriod(null),
                icon: const Icon(Icons.close),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildList() {
    final error = loadError;
    if (items.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: error != null
            ? ErrorState(message: error, onRetry: loadNextPage)
            : loading
            ? const Center(child: CircularProgressIndicator())
            : EmptyState(
                icon: Icons.history,
                message: _period == null
                    ? 'Još nemate aktivnosti. Ovdje će biti vaše rezervacije, '
                          'otkazivanja i završeni termini.'
                    : 'Nema aktivnosti u izabranom periodu.',
              ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      sliver: SliverList.separated(
        itemCount: items.length + (hasMore ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
        itemBuilder: (context, index) {
          if (index == items.length) {
            return error != null
                ? ErrorState(message: error, onRetry: loadNextPage)
                : NextPageLoader(key: ValueKey(page), onShown: onListEnd);
          }
          final activity = items[index];
          return ActivityCard(
            activity: activity,
            onTap: () =>
                context.push(reservationDetailsPath(activity.reservationId)),
          );
        },
      ),
    );
  }
}

/// Sažetak izabranog perioda.
class _SummaryCard extends StatelessWidget {
  const _SummaryCard(this.summary);

  final UserActivitySummary summary;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.sm,
          children: [
            Expanded(
              child: _SummaryItem('Završeno', '${summary.completedCount}'),
            ),
            Expanded(
              child: _SummaryItem('Otkazano', '${summary.cancelledCount}'),
            ),
            Expanded(
              child: _SummaryItem(
                'Najčešći sport',
                summary.topSportName ?? '—',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryItem extends StatelessWidget {
  const _SummaryItem(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: textTheme.bodyMedium?.copyWith(color: colors.textSecondary),
        ),
        Text(
          value,
          style: textTheme.titleMedium?.copyWith(
            color: colors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
