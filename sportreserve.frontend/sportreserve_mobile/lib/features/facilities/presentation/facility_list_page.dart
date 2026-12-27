import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../../route_paths.dart';
import '../data/facility_api.dart';
import '../data/public_facility.dart';
import 'facility_card.dart';
import 'facility_filters.dart';

/// Početni ekran (mockup 05): pretraga, filteri i lista objekata koja se dopunjuje skrolanjem.
class FacilityListPage extends ConsumerStatefulWidget {
  const FacilityListPage({super.key});

  @override
  ConsumerState<FacilityListPage> createState() => _FacilityListPageState();
}

class _FacilityListPageState extends ConsumerState<FacilityListPage> {
  static const int _pageSize = 10;

  // Pretraga kreće tek kad korisnik zastane s kucanjem, da svako slovo ne bude zahtjev.
  static const Duration _searchDelay = Duration(milliseconds: 400);

  Timer? _searchTimer;
  List<City> _cities = const [];
  List<Sport> _sports = const [];
  String? _lookupError;

  String _fts = '';
  int? _cityId;
  int? _sportId;
  int? _maxPrice;
  FacilitySort _sort = FacilitySort.name;

  final List<PublicFacility> _facilities = [];
  int _page = 0;
  int _totalCount = 0;
  bool _loading = false;
  String? _error;

  // Odgovor starijeg zahtjeva se odbacuje, da ne prepiše rezultat novijeg filtera.
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    super.dispose();
  }

  bool get _hasMore => _page * _pageSize < _totalCount;

  Future<void> _loadAll() => Future.wait([_loadLookups(), _reload()]);

  Future<void> _loadLookups() async {
    final api = ref.read(facilityApiProvider);
    setState(() => _lookupError = null);
    try {
      await Future.wait([
        api.getCities().then((cities) => _cities = cities),
        api.getSports().then((sports) => _sports = sports),
      ]);
      if (mounted) setState(() {});
    } on ApiException catch (e) {
      if (mounted) setState(() => _lookupError = e.message);
    }
  }

  /// Nova pretraga, filter ili sortiranje: lista kreće od prve stranice.
  Future<void> _reload() {
    _facilities.clear();
    _page = 0;
    _totalCount = 0;
    return _loadNextPage();
  }

  Future<void> _loadNextPage() async {
    final requestId = ++_requestId;
    final page = _page + 1;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(facilityApiProvider)
          .search(
            page: page,
            pageSize: _pageSize,
            sort: _sort,
            fts: _fts,
            cityId: _cityId,
            sportId: _sportId,
            maxPrice: _maxPrice,
          );
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _facilities.addAll(result.items);
        _page = page;
        _totalCount = result.totalCount;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  // Indikator se ponovo nacrta i kad korisnik skrola gore-dolje dok ista stranica još stiže.
  void _onListEnd() {
    if (!_loading) _loadNextPage();
  }

  void _onSearchChanged(String text) {
    _searchTimer?.cancel();
    _searchTimer = Timer(_searchDelay, () => _search(text));
  }

  void _search(String text) {
    _searchTimer?.cancel();
    final fts = text.trim();
    if (fts == _fts) return;
    _fts = fts;
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final lookupError = _lookupError;
    return Scaffold(
      body: Column(
        children: [
          _Header(onSearchChanged: _onSearchChanged, onSearch: _search),
          Expanded(
            child: lookupError != null
                ? ErrorState(message: lookupError, onRetry: _loadAll)
                : CustomScrollView(
                    slivers: [
                      SliverToBoxAdapter(child: _buildFilters(context)),
                      _buildList(),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilters(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: FacilityDropdownFilters(
            cities: _cities,
            cityId: _cityId,
            maxPrice: _maxPrice,
            onCityChanged: (id) {
              if (id == _cityId) return;
              _cityId = id;
              _reload();
            },
            onMaxPriceChanged: (price) {
              if (price == _maxPrice) return;
              _maxPrice = price;
              _reload();
            },
          ),
        ),
        SportFilterChips(
          sports: _sports,
          sportId: _sportId,
          onChanged: (id) {
            if (id == _sportId) return;
            _sportId = id;
            _reload();
          },
        ),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.xs,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _page == 0
                      ? 'Sportski objekti'
                      : 'Sportski objekti ($_totalCount)',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: context.srColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              FacilitySortMenu(
                sort: _sort,
                onChanged: (sort) {
                  if (sort == _sort) return;
                  _sort = sort;
                  _reload();
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildList() {
    final error = _error;
    if (_facilities.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: error != null
            ? ErrorState(message: error, onRetry: _loadNextPage)
            : _loading
            ? const Center(child: CircularProgressIndicator())
            : const EmptyState(
                icon: Icons.search_off,
                message: 'Nema objekata za izabranu pretragu i filtere.',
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
        itemCount: _facilities.length + (_hasMore ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
        itemBuilder: (context, index) {
          if (index == _facilities.length) {
            return error != null
                ? ErrorState(message: error, onRetry: _loadNextPage)
                : _NextPageLoader(key: ValueKey(_page), onShown: _onListEnd);
          }
          final facility = _facilities[index];
          return FacilityCard(
            facility: facility,
            onTap: () => context.push(facilityDetailsPath(facility.id)),
          );
        },
      ),
    );
  }
}

/// Zadnji element liste: kad se prvi put nacrta, traži sljedeću stranicu.
class _NextPageLoader extends StatefulWidget {
  const _NextPageLoader({super.key, required this.onShown});

  final VoidCallback onShown;

  @override
  State<_NextPageLoader> createState() => _NextPageLoaderState();
}

class _NextPageLoaderState extends State<_NextPageLoader> {
  @override
  void initState() {
    super.initState();
    // Lista se upravo crta, pa se stanje ekrana smije promijeniti tek poslije tog kadra.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onShown();
    });
  }

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(AppSpacing.lg),
    child: Center(child: CircularProgressIndicator()),
  );
}

/// Teal zaglavlje s pozdravom i pretragom po nazivu.
class _Header extends ConsumerWidget {
  const _Header({required this.onSearchChanged, required this.onSearch});

  // BaseSearchObject.Fts: najviše 100 znakova.
  static const int _maxSearchLength = 100;

  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String> onSearch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.srColors;
    final textTheme = Theme.of(context).textTheme;
    final user = ref.watch(authControllerProvider).value?.user;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: ColoredBox(
        color: colors.primary,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (user != null)
                  Text(
                    'Dobro došli, ${user.firstName}',
                    style: textTheme.bodyLarge?.copyWith(
                      color: colors.onPrimary,
                    ),
                  ),
                Text(
                  'Pronađi i rezerviši termin',
                  style: textTheme.titleLarge?.copyWith(
                    color: colors.onPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                TextField(
                  onChanged: onSearchChanged,
                  onSubmitted: onSearch,
                  textInputAction: TextInputAction.search,
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(_maxSearchLength),
                  ],
                  decoration: const InputDecoration(
                    hintText: 'Pretraži po nazivu objekta…',
                    prefixIcon: Icon(Icons.search),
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
