import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../../widgets/filter_bar.dart';
import '../../../widgets/paged_data_table.dart';
import '../../../widgets/paged_list_state.dart';
import '../../../widgets/reference_dropdown.dart';
import '../../../widgets/table_action.dart';
import '../../reference_data/data/reference_api.dart';
import '../data/app_user.dart';
import '../data/user_api.dart';
import 'user_details_view.dart';

/// Korisnici (master-details): lista korisnika, a ispod podaci i historija odabranog.
///
/// Administrator samo aktivira i deaktivira račun; lične podatke mijenja korisnik.
class UserListPage extends ConsumerStatefulWidget {
  const UserListPage({super.key});

  @override
  ConsumerState<UserListPage> createState() => _UserListPageState();
}

class _UserListPageState extends ConsumerState<UserListPage>
    with PagedListState<UserListPage, AppUser> {
  static const double _avatarSize = 32;

  String _search = '';
  StatusFilter _status = StatusFilter.all;
  int? _cityFilter;
  List<LookupOption> _cityOptions = const [];
  int? _selectedId;

  // Povećava se poslije akcije, pa se detalj odabranog korisnika ponovo učita.
  int _detailsVersion = 0;

  // Slike učitane dok je ekran otvoren.
  final Map<int, Uint8List> _images = {};

  // Čeka se broj rezervacija za dijalog; drugi klik ne otvara drugi dijalog.
  bool _preparing = false;

  @override
  void initState() {
    super.initState();
    load(1);
    _loadCities();
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  /// Filter nudi i neaktivne gradove, jer ih korisnici i dalje mogu imati.
  Future<void> _loadCities() async {
    try {
      final cities = await loadLookup(ref.read(referenceApiProvider), 'cities');
      if (mounted) setState(() => _cityOptions = cities);
    } on ApiException catch (e) {
      _showMessage(e.message);
    }
  }

  @override
  Future<PagedResult<AppUser>> fetch(int page, int pageSize) async {
    final users = await ref
        .read(referenceApiProvider)
        .search(
          UserApi.resource,
          AppUser.fromJson,
          page: page,
          pageSize: pageSize,
          fts: _search,
          isActive: _status.isActive,
          filters: {if (_cityFilter != null) 'cityId': '$_cityFilter'},
        );
    // Tabela ne čeka slike; dok ne stignu, stoje inicijali.
    if (mounted) {
      for (final user in users.items) {
        if (user.hasImage && !_images.containsKey(user.id)) _loadImage(user.id);
      }
    }
    return users;
  }

  Future<void> _loadImage(int userId) async {
    try {
      final image = await ref.read(userApiProvider).getImage(userId);
      if (mounted) setState(() => _images[userId] = image);
    } on ApiException {
      // Slika nije bitna za rad s listom, pa bez nje ostaju inicijali.
    }
  }

  @override
  int idOf(AppUser row) => row.id;

  void _onSearch(String text, StatusFilter status) {
    _search = text;
    _status = status;
    reloadFromStart();
  }

  /// Broj rezervacija se čita neposredno prije dijaloga, da ne bude onaj iz ranije učitanog detalja.
  Future<void> _deactivate(AppUser user) async {
    setState(() => _preparing = true);
    final AppUserDetails details;
    try {
      details = await ref
          .read(referenceApiProvider)
          .getById(UserApi.resource, user.id, AppUserDetails.fromJson);
    } on ApiException catch (e) {
      _showMessage(e.message);
      return;
    } finally {
      if (mounted) setState(() => _preparing = false);
    }
    if (!mounted) return;

    final count = details.upcomingReservationCount;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Deaktivacija: ${user.fullName}',
      message:
          'Korisnik ${user.fullName} se više neće moći prijaviti. '
          '${count == 0 ? 'Nema predstojećih rezervacija.' : 'Broj predstojećih rezervacija koje će biti otkazane: $count. '
                    'Otkazane rezervacije se ne vraćaju ponovnom aktivacijom.'}',
      confirmLabel: 'Deaktiviraj',
      destructive: true,
    );
    if (!confirmed) return;
    await _runAction(
      () => ref.read(userApiProvider).deactivate(user.id),
      'Korisnik ${user.fullName} je deaktiviran.',
    );
  }

  Future<void> _activate(AppUser user) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Aktivacija: ${user.fullName}',
      message:
          'Korisnik ${user.fullName} će se ponovo moći prijaviti. '
          'Ranije otkazane rezervacije ostaju otkazane.',
      confirmLabel: 'Aktiviraj',
    );
    if (!confirmed) return;
    await _runAction(
      () => ref.read(userApiProvider).activate(user.id),
      'Korisnik ${user.fullName} je aktiviran.',
    );
  }

  Future<void> _runAction(
    Future<AppUserDetails> Function() action,
    String message,
  ) => runRowAction(
    action,
    successMessage: (_) => message,
    onSuccess: (_) => _detailsVersion++,
    // Uz filter statusa korisnik poslije akcije nestaje s liste, pa zadnja stranica može ostati prazna.
    reloadPage: () => _status == StatusFilter.all ? page : pageAfterDelete(),
  );

  Widget _userCell(AppUser user) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      ProfileAvatar(
        firstName: user.firstName,
        lastName: user.lastName,
        image: _images[user.id],
        size: _avatarSize,
      ),
      const SizedBox(width: AppSpacing.md),
      Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            user.fullName,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          Text(
            user.email,
            style: TextStyle(color: context.srColors.textSecondary),
          ),
        ],
      ),
    ],
  );

  List<PagedColumn<AppUser>> get _columns => [
    PagedColumn('Korisnik', _userCell),
    PagedColumn('Telefon', (user) => Text(user.phone)),
    PagedColumn('Grad', (user) => Text(user.cityName ?? '—')),
    PagedColumn(
      'Registrovan',
      (user) => Text(DateFormatter.date(user.registeredAt)),
    ),
    PagedColumn(
      'Status',
      (user) => user.isActive
          ? const StatusChip(label: 'Aktivan', variant: StatusVariant.success)
          : const StatusChip(
              label: 'Neaktivan',
              variant: StatusVariant.neutral,
            ),
    ),
    PagedColumn('Akcije', _action),
  ];

  Widget _action(AppUser user) {
    final busy = actionBusy || _preparing;
    return user.isActive
        ? TableAction(
            label: 'Deaktiviraj',
            icon: Icons.toggle_off_outlined,
            destructive: true,
            onPressed: busy ? null : () => _deactivate(user),
          )
        : TableAction(
            label: 'Aktiviraj',
            icon: Icons.toggle_on_outlined,
            onPressed: busy ? null : () => _activate(user),
          );
  }

  @override
  Widget build(BuildContext context) {
    final selectedId = _selectedId;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Lista korisnika',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: context.srColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          FilterBar(
            onSearch: _onSearch,
            searchHint: 'Ime, prezime ili email…',
            choices: [
              FilterChoice(
                label: 'Grad',
                allLabel: 'Svi gradovi',
                options: _cityOptions,
                onChanged: (id) => _cityFilter = id,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          PagedDataTable<AppUser>(
            columns: _columns,
            rows: rows,
            totalCount: result?.totalCount ?? 0,
            page: page,
            pageSize: PagedListState.pageSize,
            onPageChanged: changePage,
            loading: loading,
            errorMessage: error,
            onRetry: () => load(page),
            emptyMessage: 'Nema korisnika za zadanu pretragu.',
            columnSpacing: AppSpacing.xl,
            onRowTap: (user) => setState(() => _selectedId = user.id),
            isSelected: (user) => user.id == selectedId,
          ),
          const SizedBox(height: AppSpacing.xxl),
          if (selectedId == null)
            const Card(
              child: EmptyState(
                icon: Icons.touch_app_outlined,
                message:
                    'Odaberite korisnika u tabeli da vidite detalje i '
                    'historiju rezervacija.',
              ),
            )
          else
            UserDetailsView(
              key: ValueKey((selectedId, _detailsVersion)),
              userId: selectedId,
              image: _images[selectedId],
            ),
        ],
      ),
    );
  }
}
