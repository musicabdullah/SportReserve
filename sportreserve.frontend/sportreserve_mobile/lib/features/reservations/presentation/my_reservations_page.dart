import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../../route_paths.dart';
import '../../../widgets/paged_scroll_state.dart';
import '../../facilities/data/facility_api.dart';
import '../data/my_reservations_changes.dart';
import '../data/reservation_api.dart';
import 'my_reservation_card.dart';
import 'slots_page.dart';

/// Moje rezervacije (mockup 09): kartice po statusu, filteri i lista koja se dopunjuje skrolanjem.
class MyReservationsPage extends ConsumerStatefulWidget {
  const MyReservationsPage({super.key});

  @override
  ConsumerState<MyReservationsPage> createState() => _MyReservationsPageState();
}

class _MyReservationsPageState extends ConsumerState<MyReservationsPage>
    with
        SingleTickerProviderStateMixin,
        PagedScrollState<MyReservationsPage, Reservation> {
  // Koliko prošlih mjeseci nudi filter; starije rezervacije su pod "Svi mjeseci".
  static const int _pastMonths = 12;

  late final TabController _tabs = TabController(
    length: MyReservationTab.values.length,
    vsync: this,
  );

  // Od mjeseca u kojem je posljednji dan za rezervisanje, unazad.
  late final List<DateTime> _months = () {
    final now = DateTime.now();
    final last = DateTime(
      now.year,
      now.month,
      now.day + SlotsPage.maxDaysAhead,
    );
    final first = DateTime(now.year, now.month - _pastMonths);
    return [
      for (
        var month = DateTime(last.year, last.month);
        !month.isBefore(first);
        month = DateTime(month.year, month.month - 1)
      )
        month,
    ];
  }();

  List<Sport> _sports = const [];
  String? _lookupError;

  MyReservationTab _tab = MyReservationTab.all;
  DateTime? _month;
  int? _sportId;

  /// Nova rezervacija stoji prva dok se ne promijeni filter ili osvježi lista.
  int? _createdId;

  @override
  void initState() {
    super.initState();
    // Rezervacija je mogla nastati prije nego što je tab prvi put otvoren.
    _createdId = ref.read(myReservationsChangesProvider).createdId;
    _loadAll();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _loadAll() => Future.wait([_loadSports(), reload()]);

  Future<void> _loadSports() async {
    setState(() => _lookupError = null);
    try {
      final sports = await ref.read(facilityApiProvider).getSports();
      if (mounted) setState(() => _sports = sports);
    } on ApiException catch (e) {
      if (mounted) setState(() => _lookupError = e.message);
    }
  }

  @override
  Future<PagedResult<Reservation>> fetchPage(int page, int pageSize) => ref
      .read(reservationApiProvider)
      .getMine(
        page: page,
        pageSize: pageSize,
        tab: _tab,
        month: _month,
        sportId: _sportId,
      );

  Future<void> _refresh() {
    _createdId = null;
    return reload();
  }

  /// Nova rezervacija mora biti vidljiva, pa se kartica i filteri vraćaju na početne.
  void _onChanged(int? createdId) {
    _createdId = createdId;
    if (createdId != null) {
      _tab = MyReservationTab.all;
      _tabs.index = _tab.index;
      _month = null;
      _sportId = null;
    }
    reload();
  }

  void _onTabChanged(int index) {
    final tab = MyReservationTab.values[index];
    if (tab == _tab) return;
    _tab = tab;
    _refresh();
  }

  /// Učitane rezervacije podijeljene na predstojeće i ostale, istim uslovom kao na backendu.
  ///
  /// Dijele se pri svakom crtanju, jer termin može početi dok je lista otvorena. Nova je prva među
  /// predstojećim: njih je najviše tri i backend ih šalje prve, pa je uvijek na prvoj stranici.
  ({List<Reservation> upcoming, List<Reservation> earlier}) _split() {
    final now = DateTime.now();
    final upcoming = <Reservation>[];
    final earlier = <Reservation>[];
    for (final reservation in items) {
      if (reservation.statusCode != ReservationStatus.confirmedCode ||
          !reservation.startUtc.isAfter(now)) {
        earlier.add(reservation);
      } else if (reservation.id == _createdId) {
        upcoming.insert(0, reservation);
      } else {
        upcoming.add(reservation);
      }
    }
    return (upcoming: upcoming, earlier: earlier);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(myReservationsChangesProvider, (_, change) {
      // Pri odjavi se stanje vraća na 0, a tada nema šta učitati.
      if (change.version > 0) _onChanged(change.createdId);
    });
    final lookupError = _lookupError;
    return Scaffold(
      appBar: AppBar(title: const Text('Moje rezervacije')),
      body: lookupError != null
          ? ErrorState(message: lookupError, onRetry: _loadAll)
          : RefreshIndicator(
              onRefresh: _refresh,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    sliver: SliverToBoxAdapter(child: _buildFilters()),
                  ),
                  _buildList(),
                ],
              ),
            ),
    );
  }

  Widget _buildFilters() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StatusTabs(controller: _tabs, onTap: _onTabChanged),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: SrDropdownField<DateTime?>(
                label: 'Period',
                initialValue: _month,
                items: [
                  const DropdownMenuItem(child: Text('Svi mjeseci')),
                  for (final month in _months)
                    DropdownMenuItem(
                      value: month,
                      child: Text(DateFormatter.monthYear(month)),
                    ),
                ],
                onChanged: (month) {
                  if (month == _month) return;
                  _month = month;
                  _refresh();
                },
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: SrDropdownField<int?>(
                label: 'Sport',
                initialValue: _sportId,
                items: [
                  const DropdownMenuItem(child: Text('Svi sportovi')),
                  for (final sport in _sports)
                    DropdownMenuItem(value: sport.id, child: Text(sport.name)),
                ],
                onChanged: (id) {
                  if (id == _sportId) return;
                  _sportId = id;
                  _refresh();
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildList() {
    final error = loadError;
    if (items.isEmpty) {
      final filtered =
          _tab != MyReservationTab.all || _month != null || _sportId != null;
      return SliverFillRemaining(
        hasScrollBody: false,
        child: error != null
            ? ErrorState(message: error, onRetry: loadNextPage)
            : loading
            ? const Center(child: CircularProgressIndicator())
            : EmptyState(
                icon: Icons.event_note,
                message: filtered
                    ? 'Nema rezervacija za izabrane filtere.'
                    : 'Još nemate rezervacija. Pronađite objekat i '
                          'rezervišite termin.',
              ),
      );
    }

    final (:upcoming, :earlier) = _split();
    final reservations = [...upcoming, ...earlier];
    final showSections = _tab == MyReservationTab.all;
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      sliver: SliverList.separated(
        itemCount: reservations.length + (hasMore ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
        itemBuilder: (context, index) {
          if (index == reservations.length) {
            return error != null
                ? ErrorState(message: error, onRetry: loadNextPage)
                : NextPageLoader(key: ValueKey(page), onShown: onListEnd);
          }
          final reservation = reservations[index];
          final isUpcoming = index < upcoming.length;
          final card = MyReservationCard(
            reservation: reservation,
            upcoming: isUpcoming,
            onTap: () => context.push(reservationDetailsPath(reservation.id)),
          );
          if (!showSections || (index != 0 && index != upcoming.length)) {
            return card;
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.sm,
            children: [FieldLabel(isUpcoming ? 'Predstojeće' : 'Ranije'), card],
          );
        },
      ),
    );
  }
}

/// Kartice po statusu: izabrana je bijela na sivoj traci.
class _StatusTabs extends StatelessWidget {
  const _StatusTabs({required this.controller, required this.onTap});

  final TabController controller;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    final labelStyle = Theme.of(context).textTheme.labelLarge
        ?.copyWith(fontWeight: FontWeight.w600);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xs),
      decoration: BoxDecoration(
        color: colors.neutralContainer,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: TabBar(
        controller: controller,
        onTap: onTap,
        labelPadding: EdgeInsets.zero,
        labelColor: colors.primary,
        unselectedLabelColor: colors.textPrimary,
        labelStyle: labelStyle,
        unselectedLabelStyle: labelStyle,
        indicatorSize: TabBarIndicatorSize.tab,
        indicator: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(AppRadius.button),
        ),
        dividerHeight: 0,
        tabs: [for (final tab in MyReservationTab.values) Tab(text: tab.label)],
      ),
    );
  }
}
