import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../../widgets/filter_bar.dart';
import '../../../widgets/paged_data_table.dart';
import '../../../widgets/table_action.dart';
import '../data/reference_api.dart';
import 'reference_definition.dart';
import 'reference_form_dialog.dart';

/// Lista šifarnika (mockup 02): naslov s dugmetom za novi zapis, filter traka i tabela.
///
/// Poslije snimanja zapis je na vrhu liste bez ručnog osvježavanja (upute §6), iako backend
/// sortira po nazivu: sačuvani zapis se prikači na vrh dok se ne promijeni pretraga ili stranica.
class ReferenceListPage<T extends ReferenceRecord>
    extends ConsumerStatefulWidget {
  const ReferenceListPage({super.key, required this.definition});

  final ReferenceDefinition<T> definition;

  @override
  ConsumerState<ReferenceListPage<T>> createState() =>
      _ReferenceListPageState<T>();
}

class _ReferenceListPageState<T extends ReferenceRecord>
    extends ConsumerState<ReferenceListPage<T>> {
  // PagingRules.DefaultPageSize na backendu.
  static const int _pageSize = 20;

  String _search = '';
  StatusFilter _status = StatusFilter.all;
  int _page = 1;
  PagedResult<T>? _result;
  bool _loading = false;
  String? _error;
  T? _pinned;

  // Aktivacija, deaktivacija ili brisanje u toku: akcije redova su onemogućene, pa dupli klik
  // ne šalje dva zahtjeva.
  bool _actionBusy = false;

  // Odgovor starijeg zahtjeva (npr. brzi klikovi po stranicama) ne smije prepisati noviji.
  int _requestId = 0;

  ReferenceDefinition<T> get _definition => widget.definition;

  @override
  void initState() {
    super.initState();
    _load(1);
  }

  Future<void> _load(int page) async {
    final requestId = ++_requestId;
    setState(() {
      _page = page;
      _loading = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(referenceApiProvider)
          .search(
            _definition.resource,
            _definition.fromJson,
            page: page,
            pageSize: _pageSize,
            fts: _search,
            isActive: _status.isActive,
          );
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _result = result;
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

  List<T> get _rows {
    final items = _result?.items ?? const [];
    final pinned = _pinned;
    if (pinned == null) return items;
    final rows = [pinned, ...items.where((item) => item.id != pinned.id)];
    // Prikačeni zapis zauzme mjesto posljednjeg, pa stranica i "Prikazano 1–20" ostaju tačni.
    if (rows.length > _pageSize) rows.removeLast();
    return rows;
  }

  void _onSearch(String text, StatusFilter status) {
    _search = text;
    _status = status;
    _pinned = null;
    _load(1);
  }

  void _onPageChanged(int page) {
    _pinned = null;
    _load(page);
  }

  Future<void> _openForm([T? record]) async {
    final messenger = ScaffoldMessenger.of(context);
    final saved = await showDialog<T>(
      context: context,
      builder: (_) =>
          ReferenceFormDialog<T>(definition: _definition, record: record),
    );
    if (saved == null || !mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          _definition.successMessage(
            saved.name,
            record == null ? 'dodan' : 'izmijenjen',
          ),
        ),
      ),
    );
    _pinned = saved;
    _load(1);
  }

  Future<void> _toggleActive(T record) async {
    final messenger = ScaffoldMessenger.of(context);
    final deactivate = record.isActive;
    if (deactivate) {
      final confirmed = await showConfirmDialog(
        context,
        title: 'Deaktivacija: ${record.name}',
        message:
            '${_definition.entityLabel} ${record.name} više neće biti '
            '${_definition.gendered('ponuđen')} '
            'za izbor u aplikacijama. Zapis možete ponovo aktivirati.',
        confirmLabel: 'Deaktiviraj',
        destructive: true,
      );
      if (!confirmed) return;
    }
    setState(() => _actionBusy = true);
    try {
      final saved = await ref.read(referenceApiProvider).update(
        _definition.resource,
        record.id,
        {...record.toRequestJson(), 'isActive': !deactivate},
        _definition.fromJson,
      );
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _definition.successMessage(
              saved.name,
              deactivate ? 'deaktiviran' : 'aktiviran',
            ),
          ),
        ),
      );
      if (_pinned?.id == saved.id) _pinned = saved;
      _load(_page);
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  Future<void> _delete(T record) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showConfirmDialog(
      context,
      title: 'Brisanje: ${record.name}',
      message:
          '${_definition.entityLabel} ${record.name} će biti trajno '
          '${_definition.gendered('obrisan')}. '
          'Ova akcija se ne može poništiti.',
      confirmLabel: 'Obriši',
      destructive: true,
    );
    if (!confirmed) return;
    setState(() => _actionBusy = true);
    try {
      await ref
          .read(referenceApiProvider)
          .delete(_definition.resource, record.id);
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(_definition.successMessage(record.name, 'obrisan')),
        ),
      );
      if (_pinned?.id == record.id) _pinned = null;
      // Obrisan posljednji zapis stranice: prelazi se na prethodnu.
      final lastOnPage = (_result?.items.length ?? 0) <= 1;
      _load(lastOnPage && _page > 1 ? _page - 1 : _page);
    } on ApiException catch (e) {
      // Npr. "u upotrebi": poruka backenda kaže ko koristi zapis.
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  List<PagedColumn<T>> get _columns => [
    PagedColumn(
      'Naziv',
      (record) => Text(
        record.name,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    ..._definition.extraColumns,
    PagedColumn(
      'Status',
      (record) => record.isActive
          ? const StatusChip(label: 'Aktivan', variant: StatusVariant.success)
          : const StatusChip(
              label: 'Neaktivan',
              variant: StatusVariant.neutral,
            ),
    ),
    PagedColumn('Akcije', _actions),
  ];

  Widget _actions(T record) {
    final definition = _definition;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        TableAction(
          label: 'Uredi',
          icon: Icons.edit_outlined,
          onPressed: () => _openForm(record),
          disabledReason: definition.editLock?.call(record),
        ),
        record.isActive
            ? TableAction(
                label: 'Deaktiviraj',
                icon: Icons.toggle_off_outlined,
                destructive: true,
                onPressed: _actionBusy ? null : () => _toggleActive(record),
                disabledReason: definition.deactivateLock?.call(record),
              )
            : TableAction(
                label: 'Aktiviraj',
                icon: Icons.toggle_on_outlined,
                onPressed: _actionBusy ? null : () => _toggleActive(record),
              ),
        TableAction(
          label: 'Obriši',
          icon: Icons.delete_outline,
          destructive: true,
          onPressed: _actionBusy ? null : () => _delete(record),
          disabledReason: definition.deleteLock?.call(record),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _definition.listTitle,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: () => _openForm(),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, AppSpacing.buttonHeight),
                ),
                icon: const Icon(Icons.add),
                label: Text(_definition.newLabel),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          FilterBar(onSearch: _onSearch),
          const SizedBox(height: AppSpacing.xl),
          PagedDataTable<T>(
            columns: _columns,
            rows: _rows,
            totalCount: _result?.totalCount ?? 0,
            page: _page,
            pageSize: _pageSize,
            onPageChanged: _onPageChanged,
            loading: _loading,
            errorMessage: _error,
            onRetry: () => _load(_page),
            emptyMessage: 'Nema zapisa za zadanu pretragu.',
          ),
        ],
      ),
    );
  }
}
