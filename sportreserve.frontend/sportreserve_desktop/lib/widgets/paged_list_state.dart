import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

/// Zajedničko stanje desktop liste sa serverskom paginacijom (`PagedDataTable`).
///
/// Ekran daje [fetch] (jedna stranica sa svojim filterima) i [idOf]. Mixin pamti stranicu, odgovor,
/// učitavanje i grešku, a pored toga:
/// - odbacuje odgovor starijeg zahtjeva (npr. brzi klikovi po stranicama), da ne prepiše noviji;
/// - drži sačuvani zapis na vrhu liste dok se ne promijeni pretraga ili stranica (upute §6), iako
///   backend sortira drugačije;
/// - dok traje akcija nad redom ([actionBusy]) akcije redova su onemogućene, pa dupli klik ne šalje
///   dva zahtjeva.
mixin PagedListState<W extends ConsumerStatefulWidget, T> on ConsumerState<W> {
  // PagingRules.DefaultPageSize na backendu.
  static const int pageSize = 20;

  int page = 1;
  PagedResult<T>? result;
  bool loading = false;
  String? error;
  T? pinned;
  bool actionBusy = false;

  /// Učitani zapisi koji se koriste, pa se ne mogu obrisati.
  Set<int> usedIds = const {};

  int _requestId = 0;

  /// Jedna stranica liste s trenutnim filterima ekrana.
  Future<PagedResult<T>> fetch(int page, int pageSize);

  int idOf(T row);

  /// Koji od zapisa [ids] su u upotrebi; ekran s brisanjem pita backend.
  Future<Set<int>> fetchUsedIds(Set<int> ids) async => const {};

  Future<Set<int>> _loadUsedIds(PagedResult<T> loaded) async {
    // Prikačeni zapis je na vrhu tabele i kad nije na ovoj stranici.
    final pinnedRow = pinned;
    final ids = {
      ...loaded.items.map(idOf),
      if (pinnedRow != null) idOf(pinnedRow),
    };
    if (ids.isEmpty) return const {};
    try {
      return await fetchUsedIds(ids);
    } on ApiException {
      // Lista radi i bez ovog podatka: brisanje tada odbije backend, uz razlog.
      return const {};
    }
  }

  Future<void> load(int page) async {
    final requestId = ++_requestId;
    setState(() {
      this.page = page;
      loading = true;
      error = null;
    });
    try {
      final loaded = await fetch(page, pageSize);
      if (!mounted || requestId != _requestId) return;
      final used = await _loadUsedIds(loaded);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        result = loaded;
        usedIds = used;
        loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        error = e.message;
        loading = false;
      });
    }
  }

  /// Redovi za tabelu: prikačeni zapis prvi, pa stranica bez njega.
  List<T> get rows {
    final items = result?.items ?? const [];
    final pinnedRow = pinned;
    if (pinnedRow == null) return items;
    final pinnedId = idOf(pinnedRow);
    final rows = [pinnedRow, ...items.where((item) => idOf(item) != pinnedId)];
    // Prikačeni zapis zauzme mjesto posljednjeg, pa stranica i "Prikazano 1–20" ostaju tačni.
    if (rows.length > pageSize) rows.removeLast();
    return rows;
  }

  /// Promijenjena pretraga ili filter: prikačeni zapis više ne važi, kreće se od prve stranice.
  void reloadFromStart() {
    pinned = null;
    load(1);
  }

  void changePage(int page) {
    pinned = null;
    load(page);
  }

  /// Poslije snimanja forme: zapis ide na vrh prve stranice.
  void pinSaved(T saved) {
    pinned = saved;
    load(1);
  }

  /// Akcija nad redom (aktivacija, deaktivacija, brisanje): poruka uspjeha ili poruka backenda,
  /// pa ponovo učitana stranica. [onSuccess] dobije rezultat akcije prije učitavanja.
  Future<void> runRowAction<R>(
    Future<R> Function() action, {
    required String Function(R result) successMessage,
    void Function(R result)? onSuccess,
    int Function()? reloadPage,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => actionBusy = true);
    try {
      final value = await action();
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(successMessage(value))));
      onSuccess?.call(value);
      load(reloadPage?.call() ?? page);
    } on ApiException catch (e) {
      // Npr. predstojeće rezervacije ili "u upotrebi": poruka backenda kaže razlog.
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => actionBusy = false);
    }
  }

  /// Stranica poslije brisanja: kad je obrisan posljednji zapis stranice, prelazi se na prethodnu.
  int pageAfterDelete() {
    final lastOnPage = (result?.items.length ?? 0) <= 1;
    return lastOnPage && page > 1 ? page - 1 : page;
  }
}
