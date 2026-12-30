import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../../shell/navigation_items.dart';
import '../../../widgets/picker_fields.dart';
import '../../schedule/data/local_time.dart';
import '../data/dashboard.dart';
import '../data/dashboard_api.dart';
import '../data/dashboard_period.dart';
import 'daily_chart.dart';
import 'dashboard_section.dart';
import 'recent_reservations.dart';
import 'sport_shares.dart';
import 'stat_card.dart';

/// Početni ekran administratora (mockup 01): pokazatelji za period, zadano tekući mjesec.
class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});

  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> {
  // Period: pet godina unazad i unaprijed, kao na ekranu rezervacija.
  static const int _filterYears = 5;
  static const double _dateFieldWidth = 200;
  static const String _emptyPeriod = 'Nema rezervacija u odabranom periodu.';

  late DateTime _from;
  late DateTime _to;
  Dashboard? _dashboard;
  bool _loading = false;
  String? _error;

  // Greška backenda za period (npr. duži od 366 dana); važi dok se datum ne promijeni.
  String? _serverPeriodError;

  String? get _periodError =>
      Validators.periodEnd(() => _from)(_to) ?? _serverPeriodError;

  @override
  void initState() {
    super.initState();
    final now = today();
    final remembered = ref.read(dashboardPeriodProvider);
    _from = remembered?.from ?? DateTime(now.year, now.month);
    _to = remembered?.to ?? DateTime(now.year, now.month + 1, 0);
    _load();
  }

  /// Dok zahtjev traje "Primijeni" je onemogućen, pa nema dva odgovora za različite periode.
  Future<void> _load() async {
    if (_periodError != null) return;
    final from = _from;
    final to = _to;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final loaded = await ref.read(dashboardApiProvider).get(from, to);
      if (!mounted) return;
      ref.read(dashboardPeriodProvider.notifier).remember((
        from: loaded.from,
        to: loaded.to,
      ));
      setState(() => _dashboard = loaded);
    } on ApiException catch (e) {
      if (!mounted) return;
      final periodError = e.fieldError('dateTo');
      setState(() {
        if (periodError != null) {
          // Datum promijenjen dok je zahtjev trajao: greška se ne odnosi na novi period.
          if (from == _from && to == _to) _serverPeriodError = periodError;
        } else {
          _error = e.message;
        }
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _open(String path, [Map<String, String> query = const {}]) =>
      context.go(pathWithBack(path, from: dashboardPath, query: query));

  void _openReservations(Map<String, String> query) =>
      _open(reservationsPath, query);

  /// Izabrani datumi još nisu primijenjeni, pa brojevi važe za drugi period.
  String? get _shownPeriodNote {
    final shown = _dashboard;
    return _error != null ||
            shown == null ||
            (shown.from == _from && shown.to == _to)
        ? null
        : 'Prikazan je period ${DateFormatter.date(shown.from)} – '
              '${DateFormatter.date(shown.to)}';
  }

  Widget _header() {
    final colors = context.srColors;
    final textTheme = Theme.of(context).textTheme;
    final note = _shownPeriodNote;
    final now = today();
    final firstDate = DateTime(now.year - _filterYears);
    final lastDate = DateTime(now.year + _filterYears);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pregled sistema',
                style: textTheme.titleLarge?.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (note != null)
                Text(
                  note,
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
            ],
          ),
        ),
        SizedBox(
          width: _dateFieldWidth,
          child: DatePickerField(
            label: 'Datum od',
            value: _from,
            firstDate: firstDate,
            lastDate: lastDate,
            onChanged: (date) => setState(() {
              _from = date;
              _serverPeriodError = null;
            }),
          ),
        ),
        const SizedBox(width: AppSpacing.lg),
        SizedBox(
          width: _dateFieldWidth,
          child: DatePickerField(
            label: 'Datum do',
            value: _to,
            firstDate: firstDate,
            lastDate: lastDate,
            errorText: _periodError,
            onChanged: (date) => setState(() {
              _to = date;
              _serverPeriodError = null;
            }),
          ),
        ),
        const SizedBox(width: AppSpacing.lg),
        FilledButton(
          onPressed: _loading || _periodError != null ? null : _load,
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, AppSpacing.buttonHeight),
          ),
          child: const Text('Primijeni'),
        ),
      ],
    );
  }

  Widget _cards(Dashboard dashboard) {
    final cards = [
      StatCard(
        label: 'Sportski objekti',
        value: dashboard.facilityCount,
        note: 'Aktivni: ${dashboard.activeFacilityCount}',
        onTap: () => _open(facilitiesPath),
      ),
      StatCard(
        label: 'Tereni',
        value: dashboard.courtCount,
        note: 'Aktivni: ${dashboard.activeCourtCount}',
        onTap: () => _open(courtsPath),
      ),
      StatCard(
        label: 'Registrovani korisnici',
        value: dashboard.userCount,
        note: '+${dashboard.newUserCount} u periodu',
        onTap: () => _open(usersPath),
      ),
      StatCard(
        label: 'Rezervacije u periodu',
        value: dashboard.reservationCount,
        note: 'Otkazano: ${formatPercentage(dashboard.cancelledPercentage)}',
        onTap: () => _openReservations({
          'dateFrom': dateJson(dashboard.from),
          'dateTo': dateJson(dashboard.to),
        }),
      ),
    ];
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, card) in cards.indexed) ...[
            if (index > 0) const SizedBox(width: AppSpacing.xl),
            Expanded(child: card),
          ],
        ],
      ),
    );
  }

  Widget _charts(Dashboard dashboard) {
    final isEmpty = dashboard.reservationCount == 0;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 5,
            child: DashboardSection(
              title: 'Rezervacije po danima',
              subtitle: 'Ukupan broj rezervacija po danu termina',
              child: isEmpty
                  ? const EmptyState(message: _emptyPeriod)
                  : DailyChart(days: dashboard.reservationsByDay),
            ),
          ),
          const SizedBox(width: AppSpacing.xl),
          Expanded(
            flex: 3,
            child: DashboardSection(
              title: 'Rezervacije po sportu',
              subtitle: 'Udio u ukupnom broju rezervacija',
              child: isEmpty
                  ? const EmptyState(message: _emptyPeriod)
                  : SportShares(shares: dashboard.reservationsBySport),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dashboard = _dashboard;
    final error = _error;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(),
          const SizedBox(height: AppSpacing.xl),
          if (error != null)
            Card(
              child: ErrorState(message: error, onRetry: _load),
            )
          else if (dashboard == null) ...[
            // Bez podataka i bez zahtjeva ostaje samo greška ispod polja za datum.
            if (_loading) const Center(child: CircularProgressIndicator()),
          ] else ...[
            if (_loading) const LinearProgressIndicator(),
            _cards(dashboard),
            const SizedBox(height: AppSpacing.xl),
            _charts(dashboard),
            const SizedBox(height: AppSpacing.xl),
            RecentReservations(
              reservations: dashboard.recentReservations,
              onTap: (reservation) => _openReservations({
                'date': dateJson(reservation.startUtc.toLocal()),
                'id': '${reservation.id}',
              }),
            ),
          ],
        ],
      ),
    );
  }
}
