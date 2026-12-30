import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../../widgets/filter_bar.dart';
import '../../../widgets/paged_data_table.dart';
import '../../../widgets/paged_list_state.dart';
import '../../../widgets/reference_dropdown.dart';
import '../../../widgets/table_action.dart';
import '../../courts/presentation/court_list_view.dart';
import '../../reference_data/data/reference_api.dart';
import '../../reference_data/presentation/reference_definitions.dart';
import '../data/facility.dart';
import 'facility_form_dialog.dart';

/// Sportski objekti (mockup 02, master-details): lista objekata, a ispod tereni odabranog objekta.
///
/// Klik na red bira objekat za panel terena. Sačuvan objekat je na vrhu liste i odmah odabran, pa se
/// tereni dodaju bez napuštanja ekrana.
class FacilityListPage extends ConsumerStatefulWidget {
  const FacilityListPage({super.key});

  @override
  ConsumerState<FacilityListPage> createState() => _FacilityListPageState();
}

class _FacilityListPageState extends ConsumerState<FacilityListPage>
    with PagedListState<FacilityListPage, Facility> {
  String _search = '';
  StatusFilter _status = StatusFilter.all;
  int? _cityFilter;
  int? _sportFilter;
  List<LookupOption> _cityOptions = const [];
  List<LookupOption> _sportOptions = const [];

  /// Objekat čiji su tereni u panelu.
  LookupOption? _selected;

  // Otvaranje forme čeka gradove; drugi klik u međuvremenu ne otvara drugu formu.
  bool _openingForm = false;

  @override
  void initState() {
    super.initState();
    load(1);
    _loadFilterOptions();
  }

  /// Filteri nude i neaktivne gradove i sportove, jer i uz njih postoje objekti.
  Future<void> _loadFilterOptions() async {
    final api = ref.read(referenceApiProvider);
    try {
      final [cities, sports] = await Future.wait([
        loadLookup(api, 'cities'),
        loadLookup(api, 'sports'),
      ]);
      if (!mounted) return;
      setState(() {
        _cityOptions = cities;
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
  Future<PagedResult<Facility>> fetch(int page, int pageSize) => ref
      .read(referenceApiProvider)
      .search(
        'facilities',
        Facility.fromJson,
        page: page,
        pageSize: pageSize,
        fts: _search,
        isActive: _status.isActive,
        filters: {
          if (_cityFilter != null) 'cityId': '$_cityFilter',
          if (_sportFilter != null) 'sportId': '$_sportFilter',
        },
      );

  @override
  int idOf(Facility row) => row.id;

  void _onSearch(String text, StatusFilter status) {
    _search = text;
    _status = status;
    reloadFromStart();
  }

  void _select(Facility facility) =>
      setState(() => _selected = (id: facility.id, name: facility.name));

  /// Teren je dodan, izmijenjen ili obrisan: broj terena i sportovi objekta su se promijenili.
  /// Prikačeni objekat nije nužno na stranici, pa se ponovo učita i on.
  Future<void> _onCourtsChanged() async {
    final pinnedFacility = pinned;
    if (pinnedFacility != null) {
      try {
        pinned = await ref
            .read(referenceApiProvider)
            .getById('facilities', pinnedFacility.id, Facility.fromJson);
      } on ApiException {
        // Bez svježeg zapisa se prikačeni red skida, da ne prikazuje stari broj terena.
        pinned = null;
      }
      if (!mounted) return;
    }
    load(page);
  }

  /// Gradovi za formu: aktivni, uz trenutni grad objekta kod izmjene. Bez aktivnih gradova forma novog
  /// objekta se ne otvara (upute §6), nego se nudi dodavanje grada iz modala.
  Future<({List<LookupOption> cities, int? initialCityId})?> _formCities(
    Facility? facility,
  ) async {
    final active = await loadLookup(
      ref.read(referenceApiProvider),
      'cities',
      isActive: true,
    );
    if (!mounted) return null;
    if (facility != null) {
      return (
        cities: withCurrent(active, (
          id: facility.cityId,
          name: facility.cityName,
        )),
        initialCityId: null,
      );
    }
    final cities = await requireOptions(
      context,
      options: active,
      definition: citiesDefinition,
      title: 'Nema aktivnih gradova',
      message: 'Objekat mora imati grad. Dodajte grad, pa nastavite s unosom objekta.',
    );
    if (cities == null) return null;
    // Grad upravo dodan iz modala je jedina opcija i odmah je izabran.
    return (
      cities: cities,
      initialCityId: active.isEmpty ? cities.first.id : null,
    );
  }

  Future<void> _openForm([Facility? facility]) async {
    if (_openingForm) return;
    setState(() => _openingForm = true);
    final ({List<LookupOption> cities, int? initialCityId})? form;
    try {
      form = await _formCities(facility);
    } on ApiException catch (e) {
      _showError(e.message);
      return;
    } finally {
      if (mounted) setState(() => _openingForm = false);
    }
    if (form == null || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final saved = await showDialog<Facility>(
      context: context,
      builder: (_) => FacilityFormDialog(
        cities: form!.cities,
        facility: facility,
        initialCityId: form.initialCityId,
      ),
    );
    if (saved == null || !mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Sportski objekat ${saved.name} je '
          '${facility == null ? 'dodan' : 'izmijenjen'}.',
        ),
      ),
    );
    // Novi objekat se odmah bira, da mu se dodaju tereni; izmjena osvježi naziv u panelu.
    if (facility == null || _selected?.id == saved.id) _select(saved);
    pinSaved(saved);
  }

  Future<void> _toggleActive(Facility facility) async {
    final deactivate = facility.isActive;
    if (deactivate) {
      final confirmed = await showConfirmDialog(
        context,
        title: 'Deaktivacija: ${facility.name}',
        message:
            'Objekat ${facility.name} i njegovi tereni više neće biti ponuđeni '
            'korisnicima mobilne aplikacije. Objekat možete ponovo aktivirati.',
        confirmLabel: 'Deaktiviraj',
        destructive: true,
      );
      if (!confirmed) return;
    }
    await runRowAction(
      () => ref.read(referenceApiProvider).update('facilities', facility.id, {
        ...facility.toRequestJson(),
        'isActive': !deactivate,
      }, Facility.fromJson),
      successMessage: (saved) =>
          'Sportski objekat ${saved.name} je '
          '${deactivate ? 'deaktiviran' : 'aktiviran'}.',
      onSuccess: (saved) {
        if (pinned?.id == saved.id) pinned = saved;
      },
      // Uz filter statusa zapis poslije akcije nestaje s liste, pa zadnja stranica može ostati prazna.
      reloadPage: () => _status == StatusFilter.all ? page : pageAfterDelete(),
    );
  }

  Future<void> _delete(Facility facility) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Brisanje: ${facility.name}',
      message:
          'Sportski objekat ${facility.name} će biti trajno obrisan. '
          'Ova akcija se ne može poništiti.',
      confirmLabel: 'Obriši',
      destructive: true,
    );
    if (!confirmed) return;
    await runRowAction(
      () => ref.read(referenceApiProvider).delete('facilities', facility.id),
      successMessage: (_) => 'Sportski objekat ${facility.name} je obrisan.',
      onSuccess: (_) {
        if (pinned?.id == facility.id) pinned = null;
        if (_selected?.id == facility.id) _selected = null;
      },
      reloadPage: pageAfterDelete,
    );
  }

  List<PagedColumn<Facility>> get _columns => [
    PagedColumn(
      'Naziv',
      (facility) => Text(
        facility.name,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    PagedColumn('Grad', (facility) => Text(facility.cityName)),
    PagedColumn('Adresa', (facility) => Text(facility.address)),
    PagedColumn(
      'Sportovi',
      (facility) =>
          Text(facility.sports.isEmpty ? '—' : facility.sports.join(', ')),
    ),
    PagedColumn('Tereni', (facility) => Text('${facility.courtCount}')),
    PagedColumn(
      'Status',
      (facility) => facility.isActive
          ? const StatusChip(label: 'Aktivan', variant: StatusVariant.success)
          : const StatusChip(
              label: 'Neaktivan',
              variant: StatusVariant.neutral,
            ),
    ),
    PagedColumn('Akcije', _actions),
  ];

  Widget _actions(Facility facility) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      TableAction(
        label: 'Uredi',
        icon: Icons.edit_outlined,
        onPressed: _openingForm ? null : () => _openForm(facility),
      ),
      facility.isActive
          ? TableAction(
              label: 'Deaktiviraj',
              icon: Icons.toggle_off_outlined,
              destructive: true,
              onPressed: actionBusy ? null : () => _toggleActive(facility),
            )
          : TableAction(
              label: 'Aktiviraj',
              icon: Icons.toggle_on_outlined,
              onPressed: actionBusy ? null : () => _toggleActive(facility),
            ),
      TableAction(
        label: 'Obriši',
        icon: Icons.delete_outline,
        destructive: true,
        onPressed: actionBusy ? null : () => _delete(facility),
        disabledReason: facility.courtCount > 0
            ? 'Objekat ima terene (${facility.courtCount}). Prvo obrišite '
                  'njegove terene ili ga deaktivirajte.'
            : null,
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Lista sportskih objekata',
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
                label: const Text('Novi objekat'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          FilterBar(
            onSearch: _onSearch,
            searchHint: 'Naziv ili adresa objekta…',
            choices: [
              FilterChoice(
                label: 'Grad',
                allLabel: 'Svi gradovi',
                options: _cityOptions,
                onChanged: (id) => _cityFilter = id,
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
          PagedDataTable<Facility>(
            columns: _columns,
            rows: rows,
            totalCount: result?.totalCount ?? 0,
            page: page,
            pageSize: PagedListState.pageSize,
            onPageChanged: changePage,
            loading: loading,
            errorMessage: error,
            onRetry: () => load(page),
            emptyMessage: 'Nema objekata za zadanu pretragu.',
            onRowTap: _select,
            isSelected: (facility) => facility.id == selected?.id,
          ),
          const SizedBox(height: AppSpacing.xxl),
          if (selected == null)
            const Card(
              child: EmptyState(
                icon: Icons.touch_app_outlined,
                message: 'Odaberite objekat u tabeli da vidite njegove terene.',
              ),
            )
          else
            CourtListView(
              key: ValueKey(selected.id),
              facility: selected,
              onChanged: _onCourtsChanged,
            ),
        ],
      ),
    );
  }
}
