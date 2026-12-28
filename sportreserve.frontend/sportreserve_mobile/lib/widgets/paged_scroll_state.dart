import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

/// Zajedničko stanje mobilne liste koja se dopunjuje skrolanjem.
///
/// Ekran daje [fetchPage] (jedna stranica sa svojim filterima), a [NextPageLoader] na kraju liste
/// zove [onListEnd]. Odgovor starijeg zahtjeva se odbacuje, da ne prepiše rezultat novijeg filtera.
mixin PagedScrollState<W extends ConsumerStatefulWidget, T>
    on ConsumerState<W> {
  static const int pageSize = 10;

  final List<T> items = [];

  /// Posljednja učitana stranica; 0 dok prva ne stigne.
  int page = 0;
  int totalCount = 0;
  bool loading = false;
  String? loadError;

  int _requestId = 0;

  bool get hasMore => page * pageSize < totalCount;

  /// Jedna stranica liste s trenutnim filterima ekrana.
  Future<PagedResult<T>> fetchPage(int page, int pageSize);

  /// Nova pretraga, filter ili sortiranje: lista kreće od prve stranice.
  Future<void> reload() {
    items.clear();
    page = 0;
    totalCount = 0;
    return loadNextPage();
  }

  Future<void> loadNextPage() async {
    final requestId = ++_requestId;
    final nextPage = page + 1;
    setState(() {
      loading = true;
      loadError = null;
    });
    try {
      final result = await fetchPage(nextPage, pageSize);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        items.addAll(result.items);
        page = nextPage;
        totalCount = result.totalCount;
        loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        loadError = e.message;
        loading = false;
      });
    }
  }

  // Indikator se ponovo nacrta i kad korisnik skrola gore-dolje dok ista stranica još stiže.
  void onListEnd() {
    if (!loading) loadNextPage();
  }
}

/// Zadnji element liste: kad se prvi put nacrta, traži sljedeću stranicu.
class NextPageLoader extends StatefulWidget {
  const NextPageLoader({super.key, required this.onShown});

  final VoidCallback onShown;

  @override
  State<NextPageLoader> createState() => _NextPageLoaderState();
}

class _NextPageLoaderState extends State<NextPageLoader> {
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
