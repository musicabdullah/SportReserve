import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../../widgets/filter_bar.dart';
import '../../../widgets/paged_data_table.dart';
import '../../../widgets/paged_list_state.dart';
import '../../../widgets/reference_dropdown.dart';
import '../../../widgets/table_action.dart';
import '../../reference_data/data/reference_api.dart';
import '../../reference_data/presentation/reference_definitions.dart';
import '../data/court.dart';
import 'court_form_dialog.dart';

/// Tabela terena na dva mjesta:
/// - bez [facility] je ekran "Tereni": naslov, "+ Novi teren", filteri objekat/sport/status i kolona Objekat;
/// - sa [facility] je panel "Tereni objekta" ispod liste objekata (mockup 02, master-details): samo tereni
///   tog objekta i "+ Dodaj teren", bez filter trake.
///
/// [onChanged] javlja svaku uspješnu izmjenu, da lista objekata osvježi broj terena i sportove.
class CourtListView extends ConsumerStatefulWidget {
  const CourtListView({super.key, this.facility, this.onChanged});

  final LookupOption? facility;
  final VoidCallback? onChanged;

  @override
  ConsumerState<CourtListView> createState() => _CourtListViewState();
}

class _CourtListViewState extends ConsumerState<CourtListView>
    with PagedListState<CourtListView, Court> {
  String _search = '';
  StatusFilter _status = StatusFilter.all;
  int? _facilityFilter;
  int? _sportFilter;
  List<LookupOption> _facilityOptions = const [];
  List<LookupOption> _sportOptions = const [];

  // Otvaranje forme čeka opcije padajućih lista; drugi klik u međuvremenu ne otvara drugu formu.
  bool _openingForm = false;

  LookupOption? get _facility => widget.facility;

  @override
  void initState() {
    super.initState();
    load(1);
    if (_facility == null) _loadFilterOptions();
  }

  /// Filteri nude i neaktivne objekte i sportove, jer i oni imaju terene.
  Future<void> _loadFilterOptions() async {
    final api = ref.read(referenceApiProvider);
    try {
      final [facilities, sports] = await Future.wait([
        loadLookup(api, 'facilities'),
        loadLookup(api, 'sports'),
      ]);
      if (!mounted) return;
      setState(() {
        _facilityOptions = facilities;
        _sportOptions = sports;
      });
    } on ApiException catch (e) {
      _showError(e.message);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Future<PagedResult<Court>> fetch(int page, int pageSize) {
    final facilityId = _facility?.id ?? _facilityFilter;
    return ref
        .read(referenceApiProvider)
        .search(
          'courts',
          Court.fromJson,
          page: page,
          pageSize: pageSize,
          fts: _search,
          isActive: _status.isActive,
          filters: {
            if (facilityId != null) 'sportsFacilityId': '$facilityId',
            if (_sportFilter != null) 'sportId': '$_sportFilter',
          },
        );
  }

  @override
  int idOf(Court row) => row.id;

  @override
  Future<Set<int>> fetchUsedIds(Set<int> ids) =>
      ref.read(referenceApiProvider).usedIds('courts', ids);

  void _onSearch(String text, StatusFilter status) {
    _search = text;
    _status = status;
    reloadFromStart();
  }

  /// Aktivne opcije forme. Za izmjenu se dodaju trenutne vrijednosti terena; za novi teren bez
  /// ijedne aktivne opcije forma se ne otvara (upute §6), nego se nudi dodavanje iz modala.
  Future<CourtFormOptions?> _formOptions(Court? court) async {
    final api = ref.read(referenceApiProvider);
    final needsFacility = court == null && _facility == null;
    final [sports, surfaceTypes, courtTypes, facilities] = await Future.wait([
      loadLookup(api, 'sports', isActive: true),
      loadLookup(api, 'surface-types', isActive: true),
      loadLookup(api, 'court-types', isActive: true),
      if (needsFacility)
        loadLookup(api, 'facilities', isActive: true)
      else
        Future.value(const <LookupOption>[]),
    ]);
    if (!mounted) return null;

    if (court != null) {
      return CourtFormOptions(
        sports: withCurrent(sports, (id: court.sportId, name: court.sportName)),
        surfaceTypes: withCurrent(surfaceTypes, (
          id: court.surfaceTypeId,
          name: court.surfaceTypeName,
        )),
        courtTypes: withCurrent(courtTypes, (
          id: court.courtTypeId,
          name: court.courtTypeName,
        )),
      );
    }

    if (needsFacility && facilities.isEmpty) {
      _showError(
        'Nema aktivnih objekata. Teren pripada objektu: prvo dodajte ili '
        'aktivirajte objekat na ekranu Sportski objekti.',
      );
      return null;
    }
    final requiredSports = await requireOptions(
      context,
      options: sports,
      definition: sportsDefinition,
      title: 'Nema aktivnih sportova',
      message: 'Teren mora imati sport. Dodajte sport, pa nastavite s unosom terena.',
    );
    if (requiredSports == null || !mounted) return null;
    final requiredSurfaces = await requireOptions(
      context,
      options: surfaceTypes,
      definition: surfaceTypesDefinition,
      title: 'Nema aktivnih vrsta podloge',
      message:
          'Teren mora imati vrstu podloge. Dodajte vrstu podloge, pa nastavite '
          's unosom terena.',
    );
    if (requiredSurfaces == null || !mounted) return null;
    final requiredTypes = await requireOptions(
      context,
      options: courtTypes,
      definition: courtTypesDefinition,
      title: 'Nema aktivnih tipova terena',
      message:
          'Teren mora imati tip. Dodajte tip terena, pa nastavite s unosom '
          'terena.',
    );
    if (requiredTypes == null) return null;
    return CourtFormOptions(
      sports: requiredSports,
      surfaceTypes: requiredSurfaces,
      courtTypes: requiredTypes,
      facilities: facilities,
    );
  }

  Future<void> _openForm([Court? court]) async {
    if (_openingForm) return;
    setState(() => _openingForm = true);
    final CourtFormOptions? options;
    try {
      options = await _formOptions(court);
    } on ApiException catch (e) {
      _showError(e.message);
      return;
    } finally {
      if (mounted) setState(() => _openingForm = false);
    }
    if (options == null || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final saved = await showDialog<Court>(
      context: context,
      builder: (_) =>
          CourtFormDialog(options: options!, court: court, facility: _facility),
    );
    if (saved == null || !mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Teren ${saved.name} je ${court == null ? 'dodan' : 'izmijenjen'}.',
        ),
      ),
    );
    pinSaved(saved);
    widget.onChanged?.call();
  }

  Future<void> _toggleActive(Court court) async {
    final deactivate = court.isActive;
    if (deactivate) {
      final confirmed = await showConfirmDialog(
        context,
        title: 'Deaktivacija: ${court.name}',
        message:
            'Teren ${court.name} više neće biti ponuđen za rezervaciju. '
            'Teren možete ponovo aktivirati.',
        confirmLabel: 'Deaktiviraj',
        destructive: true,
      );
      if (!confirmed) return;
    }
    await runRowAction(
      () => ref.read(referenceApiProvider).update('courts', court.id, {
        ...court.toRequestJson(),
        'isActive': !deactivate,
      }, Court.fromJson),
      successMessage: (saved) =>
          'Teren ${saved.name} je ${deactivate ? 'deaktiviran' : 'aktiviran'}.',
      onSuccess: (saved) {
        if (pinned?.id == saved.id) pinned = saved;
        widget.onChanged?.call();
      },
      // Uz filter statusa zapis poslije akcije nestaje s liste, pa zadnja stranica može ostati prazna.
      reloadPage: () => _status == StatusFilter.all ? page : pageAfterDelete(),
    );
  }

  Future<void> _delete(Court court) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Brisanje: ${court.name}',
      message:
          'Teren ${court.name} će biti trajno obrisan zajedno s rasporedom. '
          'Ova akcija se ne može poništiti.',
      confirmLabel: 'Obriši',
      destructive: true,
    );
    if (!confirmed) return;
    await runRowAction(
      () => ref.read(referenceApiProvider).delete('courts', court.id),
      successMessage: (_) => 'Teren ${court.name} je obrisan.',
      onSuccess: (_) {
        if (pinned?.id == court.id) pinned = null;
        widget.onChanged?.call();
      },
      reloadPage: pageAfterDelete,
    );
  }

  List<PagedColumn<Court>> get _columns => [
    PagedColumn(
      'Teren',
      (court) =>
          Text(court.name, style: const TextStyle(fontWeight: FontWeight.w600)),
    ),
    if (_facility == null)
      PagedColumn('Objekat', (court) => Text(court.sportsFacilityName)),
    PagedColumn('Sport', (court) => Text(court.sportName)),
    PagedColumn('Podloga', (court) => Text(court.surfaceTypeName)),
    PagedColumn('Kapacitet', (court) => Text('${court.capacity} igrača')),
    PagedColumn(
      'Trajanje termina',
      (court) => Text('${court.slotDurationMinutes} min'),
    ),
    PagedColumn('Cijena termina', (court) => PriceText(court.price)),
    PagedColumn(
      'Status',
      (court) => court.isActive
          ? const StatusChip(label: 'Aktivan', variant: StatusVariant.success)
          : const StatusChip(
              label: 'Neaktivan',
              variant: StatusVariant.neutral,
            ),
    ),
    PagedColumn('Akcije', _actions),
  ];

  Widget _actions(Court court) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      TableAction(
        label: 'Uredi',
        icon: Icons.edit_outlined,
        onPressed: _openingForm ? null : () => _openForm(court),
      ),
      court.isActive
          ? TableAction(
              label: 'Deaktiviraj',
              icon: Icons.toggle_off_outlined,
              destructive: true,
              onPressed: actionBusy ? null : () => _toggleActive(court),
            )
          : TableAction(
              label: 'Aktiviraj',
              icon: Icons.toggle_on_outlined,
              onPressed: actionBusy ? null : () => _toggleActive(court),
            ),
      TableAction(
        label: 'Obriši',
        icon: Icons.delete_outline,
        destructive: true,
        onPressed: actionBusy ? null : () => _delete(court),
        disabledReason: usedIds.contains(court.id)
            ? TableAction.inUseReason
            : null,
      ),
    ],
  );

  Widget _table() => PagedDataTable<Court>(
    columns: _columns,
    rows: rows,
    totalCount: result?.totalCount ?? 0,
    page: page,
    pageSize: PagedListState.pageSize,
    onPageChanged: changePage,
    loading: loading,
    errorMessage: error,
    onRetry: () => load(page),
    emptyMessage: _facility == null
        ? 'Nema terena za zadanu pretragu.'
        : 'Objekat još nema terena. Dodajte prvi teren.',
  );

  Widget _header(String title, Widget button) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: context.srColors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      button,
    ],
  );

  @override
  Widget build(BuildContext context) {
    final facility = _facility;
    const buttonSize = Size(0, AppSpacing.buttonHeight);
    final onAdd = _openingForm ? null : () => _openForm();

    if (facility != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(
            'Tereni objekta: ${facility.name}',
            OutlinedButton.icon(
              onPressed: onAdd,
              style: OutlinedButton.styleFrom(minimumSize: buttonSize),
              icon: const Icon(Icons.add),
              label: const Text('Dodaj teren'),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          _table(),
        ],
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(
            'Lista terena',
            FilledButton.icon(
              onPressed: onAdd,
              style: FilledButton.styleFrom(minimumSize: buttonSize),
              icon: const Icon(Icons.add),
              label: const Text('Novi teren'),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          FilterBar(
            onSearch: _onSearch,
            searchHint: 'Naziv terena…',
            choices: [
              FilterChoice(
                label: 'Objekat',
                allLabel: 'Svi objekti',
                options: _facilityOptions,
                onChanged: (id) => _facilityFilter = id,
              ),
              FilterChoice(
                label: 'Sport',
                allLabel: 'Svi sportovi',
                options: _sportOptions,
                onChanged: (id) => _sportFilter = id,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          _table(),
        ],
      ),
    );
  }
}
