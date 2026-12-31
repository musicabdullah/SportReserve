import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../../widgets/filter_bar.dart';
import '../../../widgets/paged_data_table.dart';
import '../../../widgets/paged_list_state.dart';
import '../../../widgets/table_action.dart';
import '../data/reference_api.dart';
import 'reference_definition.dart';
import 'reference_form_dialog.dart';

/// Lista šifarnika (mockup 02): naslov s dugmetom za novi zapis, filter traka i tabela.
///
/// Poslije snimanja zapis je na vrhu liste bez ručnog osvježavanja (upute §6): to i paginaciju
/// drži `PagedListState`.
class ReferenceListPage<T extends ReferenceRecord>
    extends ConsumerStatefulWidget {
  const ReferenceListPage({super.key, required this.definition});

  final ReferenceDefinition<T> definition;

  @override
  ConsumerState<ReferenceListPage<T>> createState() =>
      _ReferenceListPageState<T>();
}

class _ReferenceListPageState<T extends ReferenceRecord>
    extends ConsumerState<ReferenceListPage<T>>
    with PagedListState<ReferenceListPage<T>, T> {
  String _search = '';
  StatusFilter _status = StatusFilter.all;

  ReferenceDefinition<T> get _definition => widget.definition;

  @override
  void initState() {
    super.initState();
    load(1);
  }

  @override
  Future<PagedResult<T>> fetch(int page, int pageSize) => ref
      .read(referenceApiProvider)
      .search(
        _definition.resource,
        _definition.fromJson,
        page: page,
        pageSize: pageSize,
        fts: _search,
        isActive: _status.isActive,
      );

  @override
  int idOf(T row) => row.id;

  @override
  Future<Set<int>> fetchUsedIds(Set<int> ids) =>
      ref.read(referenceApiProvider).usedIds(_definition.resource, ids);

  void _onSearch(String text, StatusFilter status) {
    _search = text;
    _status = status;
    reloadFromStart();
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
    pinSaved(saved);
  }

  Future<void> _toggleActive(T record) async {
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
    await runRowAction(
      () => ref.read(referenceApiProvider).update(
        _definition.resource,
        record.id,
        {...record.toRequestJson(), 'isActive': !deactivate},
        _definition.fromJson,
      ),
      successMessage: (saved) => _definition.successMessage(
        saved.name,
        deactivate ? 'deaktiviran' : 'aktiviran',
      ),
      onSuccess: (saved) {
        if (pinned?.id == saved.id) pinned = saved;
      },
      // Uz filter statusa zapis poslije akcije nestaje s liste, pa zadnja stranica može ostati prazna.
      reloadPage: () => _status == StatusFilter.all ? page : pageAfterDelete(),
    );
  }

  Future<void> _delete(T record) async {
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
    await runRowAction(
      () => ref
          .read(referenceApiProvider)
          .delete(_definition.resource, record.id),
      successMessage: (_) => _definition.successMessage(record.name, 'obrisan'),
      onSuccess: (_) {
        if (pinned?.id == record.id) pinned = null;
      },
      reloadPage: pageAfterDelete,
    );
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
                onPressed: actionBusy ? null : () => _toggleActive(record),
                disabledReason: definition.deactivateLock?.call(record),
              )
            : TableAction(
                label: 'Aktiviraj',
                icon: Icons.toggle_on_outlined,
                onPressed: actionBusy ? null : () => _toggleActive(record),
              ),
        TableAction(
          label: 'Obriši',
          icon: Icons.delete_outline,
          destructive: true,
          onPressed: actionBusy ? null : () => _delete(record),
          disabledReason:
              definition.deleteLock?.call(record) ??
              (usedIds.contains(record.id) ? TableAction.inUseReason : null),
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
            rows: rows,
            totalCount: result?.totalCount ?? 0,
            page: page,
            pageSize: PagedListState.pageSize,
            onPageChanged: changePage,
            loading: loading,
            errorMessage: error,
            onRetry: () => load(page),
            emptyMessage: 'Nema zapisa za zadanu pretragu.',
          ),
        ],
      ),
    );
  }
}
