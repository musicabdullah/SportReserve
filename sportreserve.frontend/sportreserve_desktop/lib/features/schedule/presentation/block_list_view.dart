import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../../widgets/paged_data_table.dart';
import '../../../widgets/paged_list_state.dart';
import '../../../widgets/picker_fields.dart';
import '../../../widgets/reference_dropdown.dart';
import '../../../widgets/table_action.dart';
import '../../courts/data/court.dart';
import '../../reference_data/data/reference_api.dart';
import '../../reference_data/presentation/reference_definitions.dart';
import '../data/court_block.dart';
import '../data/facility_courts.dart';
import '../data/local_time.dart';
import 'block_form_dialog.dart';

/// Tab "Blokade": filteri objekat, teren (zavisi od objekta) i period, tabela s paginacijom i forma.
///
/// Ne koristi `FilterBar`: blokade nemaju pretragu po nazivu ni status, a teren zavisi od objekta.
class BlockListView extends ConsumerStatefulWidget {
  const BlockListView({super.key});

  @override
  ConsumerState<BlockListView> createState() => _BlockListViewState();
}

class _BlockListViewState extends ConsumerState<BlockListView>
    with PagedListState<BlockListView, CourtBlock> {
  static const String _startedEdit =
      'Blokada koja je već počela se ne može mijenjati.';
  static const String _startedRemove =
      'Blokada koja je već počela se ne može ukloniti.';

  // Period filtera: pet godina unazad i unaprijed pokriva i stare zapise i planirane blokade.
  static const int _filterYears = 5;

  // Uska kolona napomene, da akcije stanu u prozor; cijela napomena je u tooltipu.
  static const double _noteMaxWidth = 160;

  List<LookupOption> _facilities = const [];
  int? _facilityId;
  List<Court> _courts = const [];
  int? _courtId;
  DateTime? _from;
  DateTime? _to;

  // Otvaranje forme čeka opcije padajućih lista; drugi klik u međuvremenu ne otvara drugu formu.
  bool _openingForm = false;

  ReferenceApi get _api => ref.read(referenceApiProvider);

  String? get _periodError => Validators.periodEnd(() => _from)(_to);

  @override
  void initState() {
    super.initState();
    load(1);
    _loadFacilities();
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _loadFacilities() async {
    try {
      final facilities = await loadLookup(_api, 'facilities');
      if (mounted) setState(() => _facilities = facilities);
    } on ApiException catch (e) {
      _showMessage(e.message);
    }
  }

  @override
  Future<PagedResult<CourtBlock>> fetch(int page, int pageSize) {
    final from = _from;
    final to = _to;
    return _api.search(
      'court-blocks',
      CourtBlock.fromJson,
      page: page,
      pageSize: pageSize,
      filters: {
        if (_facilityId != null) 'sportsFacilityId': '$_facilityId',
        if (_courtId != null) 'courtId': '$_courtId',
        if (from != null) 'dateFrom': dateJson(from),
        if (to != null) 'dateTo': dateJson(to),
      },
    );
  }

  @override
  int idOf(CourtBlock row) => row.id;

  /// Promjena filtera odmah pretražuje, kao u `FilterBar`; period "do" prije "od" se ne šalje.
  void _search() {
    if (_periodError != null) return;
    reloadFromStart();
  }

  Future<void> _selectFacility(int? facilityId) async {
    setState(() {
      _facilityId = facilityId;
      _courts = const [];
      _courtId = null;
    });
    _search();
    if (facilityId == null) return;
    try {
      final courts = await loadFacilityCourts(_api, facilityId);
      if (mounted && _facilityId == facilityId) {
        setState(() => _courts = courts);
      }
    } on ApiException catch (e) {
      _showMessage(e.message);
    }
  }

  /// Opcije forme. Nova blokada preuzima objekat i teren iz filtera. Bez ijednog objekta forma se ne
  /// otvara (upute §6), a bez aktivnog razloga blokade nudi se dodavanje razloga iz modala.
  Future<BlockFormOptions?> _formOptions(CourtBlock? block) async {
    final [facilities, reasons] = await Future.wait([
      loadLookup(_api, 'facilities'),
      loadLookup(_api, 'block-reasons', isActive: true),
    ]);
    if (!mounted) return null;

    if (block != null) {
      final courts = await loadFacilityCourts(_api, block.sportsFacilityId);
      return BlockFormOptions(
        facilities: facilities,
        reasons: withCurrent(reasons, (
          id: block.blockReasonId,
          name: block.blockReasonName,
        )),
        facilityId: block.sportsFacilityId,
        courts: courts,
        courtId: block.courtId,
      );
    }

    if (facilities.isEmpty) {
      _showMessage(
        'Nema sportskih objekata. Prvo dodajte objekat i teren, pa blokadu.',
      );
      return null;
    }
    final requiredReasons = await requireOptions(
      context,
      options: reasons,
      definition: blockReasonsDefinition,
      title: 'Nema aktivnih razloga blokade',
      message:
          'Blokada mora imati razlog. Dodajte razlog blokade, pa nastavite s '
          'unosom blokade.',
    );
    if (requiredReasons == null || !mounted) return null;
    // Tereni se čitaju ponovo, jer se oni iz filtera možda još učitavaju.
    final facilityId = _facilityId;
    final courts = facilityId == null
        ? const <Court>[]
        : await loadFacilityCourts(_api, facilityId);
    return BlockFormOptions(
      facilities: facilities,
      reasons: requiredReasons,
      facilityId: facilityId,
      courts: courts,
      courtId: courts.any((court) => court.id == _courtId) ? _courtId : null,
    );
  }

  Future<void> _openForm([CourtBlock? block]) async {
    if (_openingForm) return;
    setState(() => _openingForm = true);
    final BlockFormOptions? options;
    try {
      options = await _formOptions(block);
    } on ApiException catch (e) {
      _showMessage(e.message);
      return;
    } finally {
      if (mounted) setState(() => _openingForm = false);
    }
    if (options == null || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final saved = await showDialog<CourtBlock>(
      context: context,
      builder: (_) => BlockFormDialog(options: options!, block: block),
    );
    if (saved == null || !mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Blokada terena ${saved.courtName} '
          '${DateFormatter.date(saved.date)} '
          '${formatTimeRange(saved.start, saved.end)} je '
          '${block == null ? 'dodana' : 'izmijenjena'}.',
        ),
      ),
    );
    pinSaved(saved);
  }

  Future<void> _remove(CourtBlock block) async {
    final label =
        '${DateFormatter.date(block.date)} '
        '${formatTimeRange(block.start, block.end)}';
    final confirmed = await showConfirmDialog(
      context,
      title: 'Uklanjanje blokade',
      message:
          'Termini $label na terenu ${block.courtName} ponovo će biti '
          'slobodni za rezervaciju.',
      confirmLabel: 'Ukloni',
      destructive: true,
    );
    if (!confirmed) return;
    await runRowAction(
      () => _api.delete('court-blocks', block.id),
      successMessage: (_) =>
          'Blokada terena ${block.courtName} $label je uklonjena.',
      onSuccess: (_) {
        if (pinned?.id == block.id) pinned = null;
      },
      reloadPage: pageAfterDelete,
    );
  }

  Widget _filters() {
    final now = today();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: SrDropdownField<int?>(
                label: 'Objekat',
                initialValue: _facilityId,
                items: [
                  const DropdownMenuItem(child: Text('Svi objekti')),
                  for (final facility in _facilities)
                    DropdownMenuItem(
                      value: facility.id,
                      child: Text(facility.name),
                    ),
                ],
                onChanged: _selectFacility,
              ),
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: SrDropdownField<int?>(
                key: ValueKey('court-filter-of-$_facilityId'),
                label: 'Teren',
                initialValue: _courtId,
                items: [
                  const DropdownMenuItem(child: Text('Svi tereni')),
                  for (final court in _courts)
                    DropdownMenuItem(
                      value: court.id,
                      child: Text(courtLabel(court)),
                    ),
                ],
                onChanged: (id) {
                  setState(() => _courtId = id);
                  _search();
                },
              ),
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: DatePickerField(
                label: 'Od datuma',
                hint: 'Bez početka',
                value: _from,
                firstDate: DateTime(now.year - _filterYears),
                lastDate: DateTime(now.year + _filterYears),
                onChanged: (date) {
                  setState(() => _from = date);
                  _search();
                },
                onCleared: () {
                  setState(() => _from = null);
                  _search();
                },
              ),
            ),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: DatePickerField(
                label: 'Do datuma',
                hint: 'Bez kraja',
                value: _to,
                firstDate: DateTime(now.year - _filterYears),
                lastDate: DateTime(now.year + _filterYears),
                errorText: _periodError,
                onChanged: (date) {
                  setState(() => _to = date);
                  _search();
                },
                onCleared: () {
                  setState(() => _to = null);
                  _search();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<PagedColumn<CourtBlock>> get _columns => [
    PagedColumn(
      'Datum',
      (block) => Text(
        DateFormatter.date(block.date),
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    PagedColumn(
      'Vrijeme',
      (block) => Text(formatTimeRange(block.start, block.end)),
    ),
    PagedColumn('Objekat', (block) => Text(block.sportsFacilityName)),
    PagedColumn('Teren', (block) => Text(block.courtName)),
    PagedColumn('Razlog', (block) => Text(block.blockReasonName)),
    PagedColumn('Napomena', _noteCell),
    PagedColumn('Akcije', _actions),
  ];

  Widget _noteCell(CourtBlock block) {
    final note = block.note;
    if (note == null) return const Text('—');
    return Tooltip(
      message: note,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _noteMaxWidth),
        child: Text(note, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );
  }

  Widget _actions(CourtBlock block) {
    final started = block.startedBefore(today());
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        TableAction(
          label: 'Uredi',
          icon: Icons.edit_outlined,
          disabledReason: started ? _startedEdit : null,
          onPressed: _openingForm ? null : () => _openForm(block),
        ),
        TableAction(
          label: 'Ukloni',
          icon: Icons.delete_outline,
          destructive: true,
          disabledReason: started ? _startedRemove : null,
          onPressed: actionBusy ? null : () => _remove(block),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Blokade terena',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: context.srColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: _openingForm ? null : () => _openForm(),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, AppSpacing.buttonHeight),
                ),
                icon: const Icon(Icons.add),
                label: const Text('Nova blokada'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          _filters(),
          const SizedBox(height: AppSpacing.xl),
          PagedDataTable<CourtBlock>(
            columns: _columns,
            rows: rows,
            totalCount: result?.totalCount ?? 0,
            page: page,
            pageSize: PagedListState.pageSize,
            onPageChanged: changePage,
            loading: loading,
            errorMessage: error,
            onRetry: () => load(page),
            emptyMessage: 'Nema blokada za zadane filtere.',
          ),
        ],
      ),
    );
  }
}
