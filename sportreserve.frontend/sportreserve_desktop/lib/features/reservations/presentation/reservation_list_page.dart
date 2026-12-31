import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../../widgets/paged_data_table.dart';
import '../../../widgets/paged_list_state.dart';
import '../../../widgets/picker_fields.dart';
import '../../../widgets/reference_dropdown.dart';
import '../../courts/data/court.dart';
import '../../reference_data/data/reference_api.dart';
import '../../schedule/data/facility_courts.dart';
import '../../schedule/data/local_time.dart';
import '../data/admin_reservation_api.dart';
import 'reservation_details_panel.dart';

/// Ekran "Rezervacije" (mockup 03): filteri, tabela s paginacijom i desni panel odabrane rezervacije.
///
/// Ne koristi `FilterBar`: teren zavisi od objekta, a tu su i period i status rezervacije.
class ReservationListPage extends ConsumerStatefulWidget {
  const ReservationListPage({
    super.key,
    this.facilityId,
    this.courtId,
    this.from,
    this.to,
    this.reservationId,
  });

  /// Predfiltriranje iz linka (npr. "Otvori rezervacije" u dijalogu blokade):
  /// `?facilityId=1&courtId=5&date=2026-12-28`. Neispravna vrijednost se ignoriše, a teren
  /// važi samo uz svoj objekat. Dashboard umjesto `date` šalje period `dateFrom` i `dateTo`, a
  /// `id` otvara panel te rezervacije.
  factory ReservationListPage.fromQuery(Map<String, String> query) {
    final facilityId = int.tryParse(query['facilityId'] ?? '');
    DateTime? date(String key) {
      final value = DateTime.tryParse(query[key] ?? '');
      return value == null ? null : DateUtils.dateOnly(value);
    }

    return ReservationListPage(
      facilityId: facilityId,
      courtId: facilityId == null ? null : int.tryParse(query['courtId'] ?? ''),
      from: date('dateFrom') ?? date('date'),
      to: date('dateTo') ?? date('date'),
      reservationId: int.tryParse(query['id'] ?? ''),
    );
  }

  final int? facilityId;
  final int? courtId;
  final DateTime? from;
  final DateTime? to;
  final int? reservationId;

  @override
  ConsumerState<ReservationListPage> createState() =>
      _ReservationListPageState();
}

class _ReservationListPageState extends ConsumerState<ReservationListPage>
    with PagedListState<ReservationListPage, Reservation> {
  // BaseSearchObject.Fts: najviše 100 znakova.
  static const int _maxSearchLength = 100;

  // Period filtera: pet godina unazad i unaprijed, kao kod blokada.
  static const int _filterYears = 5;

  // Širina desnog panela, kao u mockupu 03.
  static const double _panelWidth = 340;

  // Od ove širine svi filteri stanu u jedan red (mockup 03); uže idu u dva, da se datum ne prelomi.
  static const double _singleRowFilters = 1500;

  final _search = TextEditingController();
  List<LookupOption> _facilities = const [];
  late int? _facilityId = widget.facilityId;
  List<Court> _courts = const [];
  late int? _courtId = widget.courtId;
  late DateTime? _from;
  late DateTime? _to;
  List<ReservationStatus> _statuses = const [];
  int? _statusId;
  List<LookupOption> _cancellationReasons = const [];
  late int? _selectedId = widget.reservationId;

  // Greška učitavanja opcija: bez njih su filteri i akcije panela nepotpuni.
  String? _optionsError;
  bool _optionsLoaded = false;

  ReferenceApi get _api => ref.read(referenceApiProvider);

  String? get _periodError => Validators.periodEnd(() => _from)(_to);

  /// Dodatni statusi: aktivni statusi koje je dodao administrator; `null` dok nisu učitani.
  List<LookupOption>? get _extraStatuses => _optionsLoaded
      ? [
          for (final status in _statuses)
            if (status.isActive && !status.isSystem)
              (id: status.id, name: status.name),
        ]
      : null;

  @override
  void initState() {
    super.initState();
    final from = widget.from;
    final to = widget.to;
    if (from != null && to != null) {
      _from = from;
      _to = to;
    } else {
      final now = today();
      _from = DateTime(now.year, now.month);
      _to = DateTime(now.year, now.month + 1, 0);
    }
    load(1);
    _loadOptions();
    final facilityId = _facilityId;
    if (facilityId != null) _loadCourts(facilityId);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  /// Opcije filtera i akcija panela; statusi filtera su i neaktivni, jer i oni imaju rezervacije.
  Future<void> _loadOptions() async {
    setState(() => _optionsError = null);
    try {
      final results = await Future.wait<Object>([
        loadLookup(_api, 'facilities'),
        _api.search(
          'reservation-statuses',
          ReservationStatus.fromJson,
          page: 1,
          pageSize: lookupPageSize,
        ),
        loadLookup(_api, 'cancellation-reasons', isActive: true),
      ]);
      if (!mounted) return;
      setState(() {
        _facilities = results[0] as List<LookupOption>;
        _statuses = (results[1] as PagedResult<ReservationStatus>).items;
        _cancellationReasons = results[2] as List<LookupOption>;
        _optionsLoaded = true;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _optionsError = e.message);
    }
  }

  Future<void> _loadCourts(int facilityId) async {
    try {
      final courts = await loadFacilityCourts(_api, facilityId);
      if (mounted && _facilityId == facilityId) {
        setState(() => _courts = courts);
      }
    } on ApiException catch (e) {
      _showMessage(e.message);
    }
  }

  @override
  Future<PagedResult<Reservation>> fetch(int page, int pageSize) {
    final from = _from;
    final to = _to;
    return _api.search(
      AdminReservationApi.resource,
      Reservation.fromJson,
      page: page,
      pageSize: pageSize,
      fts: _search.text.trim(),
      filters: {
        if (_facilityId != null) 'sportsFacilityId': '$_facilityId',
        if (_courtId != null) 'courtId': '$_courtId',
        if (from != null) 'dateFrom': dateJson(from),
        if (to != null) 'dateTo': dateJson(to),
        if (_statusId != null) 'reservationStatusId': '$_statusId',
      },
    );
  }

  @override
  int idOf(Reservation row) => row.id;

  /// Period "do" prije "od" se ne šalje, kao kod blokada.
  void _searchNow() {
    if (_periodError != null) return;
    reloadFromStart();
  }

  void _selectFacility(int? facilityId) {
    setState(() {
      _facilityId = facilityId;
      _courts = const [];
      _courtId = null;
    });
    _searchNow();
    if (facilityId != null) _loadCourts(facilityId);
  }

  /// Početna vrijednost dropdowna mora biti među stavkama, a opcije stižu poslije prvog crtanja.
  int? _shownValue(int? value, Iterable<int> ids) =>
      ids.contains(value) ? value : null;

  Widget _filters() {
    final now = today();
    const gap = SizedBox(width: AppSpacing.lg);
    final who = <Widget>[
      Expanded(
        flex: 2,
        child: SrTextField(
          label: 'Korisnik',
          hint: 'Ime, prezime ili email…',
          controller: _search,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _searchNow(),
          inputFormatters: [LengthLimitingTextInputFormatter(_maxSearchLength)],
        ),
      ),
      gap,
      Expanded(
        child: SrDropdownField<int?>(
          key: ValueKey('facility-filter-${_facilities.length}'),
          label: 'Objekat',
          initialValue: _shownValue(_facilityId, _facilities.map((f) => f.id)),
          items: [
            const DropdownMenuItem(child: Text('Svi objekti')),
            for (final facility in _facilities)
              DropdownMenuItem(value: facility.id, child: Text(facility.name)),
          ],
          onChanged: _selectFacility,
        ),
      ),
      gap,
      Expanded(
        child: SrDropdownField<int?>(
          key: ValueKey('court-filter-$_facilityId-${_courts.length}'),
          label: 'Teren',
          initialValue: _shownValue(_courtId, _courts.map((c) => c.id)),
          items: [
            const DropdownMenuItem(child: Text('Svi tereni')),
            for (final court in _courts)
              DropdownMenuItem(value: court.id, child: Text(courtLabel(court))),
          ],
          onChanged: (id) {
            setState(() => _courtId = id);
            _searchNow();
          },
        ),
      ),
    ];
    final when = <Widget>[
      Expanded(
        child: DatePickerField(
          label: 'Datum od',
          hint: 'Bez početka',
          value: _from,
          firstDate: DateTime(now.year - _filterYears),
          lastDate: DateTime(now.year + _filterYears),
          onChanged: (date) {
            setState(() => _from = date);
            _searchNow();
          },
          onCleared: () {
            setState(() => _from = null);
            _searchNow();
          },
        ),
      ),
      gap,
      Expanded(
        child: DatePickerField(
          label: 'Datum do',
          hint: 'Bez kraja',
          value: _to,
          firstDate: DateTime(now.year - _filterYears),
          lastDate: DateTime(now.year + _filterYears),
          errorText: _periodError,
          onChanged: (date) {
            setState(() => _to = date);
            _searchNow();
          },
          onCleared: () {
            setState(() => _to = null);
            _searchNow();
          },
        ),
      ),
      gap,
      Expanded(
        flex: 2,
        child: SrDropdownField<int?>(
          key: ValueKey('status-filter-${_statuses.length}'),
          label: 'Status',
          initialValue: _shownValue(_statusId, _statuses.map((s) => s.id)),
          items: [
            // Bez filtera statusa backend izostavlja rezervacije koje nikad nisu potvrđene.
            const DropdownMenuItem(child: Text('Svi (bez nepotvrđenih)')),
            for (final status in _statuses)
              DropdownMenuItem(value: status.id, child: Text(status.name)),
          ],
          onChanged: (id) {
            setState(() => _statusId = id);
            _searchNow();
          },
        ),
      ),
      gap,
      FilledButton.icon(
        onPressed: _searchNow,
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, AppSpacing.buttonHeight),
        ),
        icon: const Icon(Icons.search),
        label: const Text('Traži'),
      ),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: LayoutBuilder(
          builder: (context, constraints) =>
              constraints.maxWidth >= _singleRowFilters
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [...who, gap, ...when],
                )
              : Column(
                  children: [
                    Row(children: who),
                    const SizedBox(height: AppSpacing.lg),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: when,
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  /// Dva reda u ćeliji, da i status stane u tabelu pored panela.
  Widget _twoLines(String first, String second) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(first),
      Text(second, style: TextStyle(color: context.srColors.textSecondary)),
    ],
  );

  List<PagedColumn<Reservation>> get _columns => [
    PagedColumn(
      'Broj',
      (reservation) => Text(
        reservation.reservationNumber,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    PagedColumn(
      'Termin',
      (reservation) => _twoLines(
        DateFormatter.date(reservation.startUtc),
        reservationTime(reservation.startUtc, reservation.endUtc),
      ),
    ),
    PagedColumn(
      'Objekat / teren',
      (reservation) =>
          _twoLines(reservation.sportsFacilityName, reservation.courtName),
    ),
    PagedColumn('Korisnik', (reservation) => Text(reservation.userFullName)),
    PagedColumn(
      'Status',
      (reservation) => StatusChip.colored(
        label: reservation.statusName,
        color: StatusColors.fromHex(reservation.statusColor),
      ),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final selectedId = _selectedId;
    final optionsError = _optionsError;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Lista rezervacija',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: context.srColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          _filters(),
          const SizedBox(height: AppSpacing.xl),
          if (optionsError != null) ...[
            Card(
              child: ErrorState(message: optionsError, onRetry: _loadOptions),
            ),
            const SizedBox(height: AppSpacing.xl),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: PagedDataTable<Reservation>(
                  columns: _columns,
                  rows: rows,
                  totalCount: result?.totalCount ?? 0,
                  page: page,
                  pageSize: PagedListState.pageSize,
                  onPageChanged: changePage,
                  loading: loading,
                  errorMessage: error,
                  onRetry: () => load(page),
                  emptyMessage: 'Nema rezervacija za zadane filtere.',
                  columnSpacing: AppSpacing.lg,
                  // Dok akcija panela traje, drugi red bi uklonio panel i njenu poruku.
                  onRowTap: actionBusy
                      ? null
                      : (reservation) =>
                            setState(() => _selectedId = reservation.id),
                  isSelected: (reservation) => reservation.id == selectedId,
                ),
              ),
              const SizedBox(width: AppSpacing.xl),
              SizedBox(
                width: _panelWidth,
                child: selectedId == null
                    ? const Card(
                        child: EmptyState(
                          icon: Icons.touch_app_outlined,
                          message:
                              'Odaberite rezervaciju u tabeli da vidite '
                              'detalje.',
                        ),
                      )
                    : ReservationDetailsPanel(
                        key: ValueKey(selectedId),
                        reservationId: selectedId,
                        cancellationReasons: _cancellationReasons,
                        extraStatuses: _extraStatuses,
                        onBusyChanged: (busy) =>
                            setState(() => actionBusy = busy),
                        onChanged: () => load(page),
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
