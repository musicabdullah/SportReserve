import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

/// Kolona tabele: naslov i sadržaj ćelije za jedan red.
class PagedColumn<T> {
  const PagedColumn(this.label, this.cell);

  final String label;
  final Widget Function(T row) cell;
}

/// Tabela sa serverskom paginacijom (mockup 02): "Prikazano 1–20 od 47" i dugmad stranica.
///
/// Prikazuje i stanja učitavanja, greške (s ponovnim pokušajem) i prazne liste.
class PagedDataTable<T> extends StatelessWidget {
  const PagedDataTable({
    super.key,
    required this.columns,
    required this.rows,
    required this.totalCount,
    required this.page,
    required this.pageSize,
    required this.onPageChanged,
    required this.emptyMessage,
    this.loading = false,
    this.errorMessage,
    this.onRetry,
    this.onRowTap,
    this.isSelected,
    this.columnSpacing,
  });

  // Najviše ovoliko brojeva stranica je vidljivo oko trenutne.
  static const int _visiblePages = 5;

  final List<PagedColumn<T>> columns;
  final List<T> rows;
  final int totalCount;
  final int page;
  final int pageSize;
  final ValueChanged<int> onPageChanged;
  final String emptyMessage;
  final bool loading;
  final String? errorMessage;
  final VoidCallback? onRetry;

  /// Klik na red (npr. izbor objekta za panel terena). Bez njega red nije klikabilan.
  final ValueChanged<T>? onRowTap;

  /// Označen red, npr. odabrani objekat.
  final bool Function(T row)? isSelected;

  /// Razmak kolona kad tabela dijeli širinu s panelom; bez njega važi razmak teme.
  final double? columnSpacing;

  int get _pageCount => max(1, (totalCount / pageSize).ceil());

  @override
  Widget build(BuildContext context) {
    final error = errorMessage;
    final Widget content;
    if (error != null) {
      content = ErrorState(message: error, onRetry: onRetry);
    } else if (rows.isEmpty && loading) {
      content = const Padding(
        padding: EdgeInsets.all(AppSpacing.xxl),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (rows.isEmpty) {
      content = EmptyState(message: emptyMessage);
    } else {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (loading) const LinearProgressIndicator(),
          _table(context),
          // Bez ukupnog broja (npr. samo upravo sačuvan zapis van filtera) nema šta brojati.
          if (totalCount > 0) ...[const Divider(), _footer(context)],
        ],
      );
    }
    return Card(clipBehavior: Clip.antiAlias, child: content);
  }

  Widget _table(BuildContext context) {
    final colors = context.srColors;
    final textTheme = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: constraints.maxWidth),
          child: DataTable(
            headingRowColor: WidgetStatePropertyAll(colors.background),
            dividerThickness: 1,
            showCheckboxColumn: false,
            columnSpacing: columnSpacing,
            // Pune boje teme umjesto providnog Material sloja: odabran red kao indikator menija mobilne.
            dataRowColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.selected)
                  ? colors.successContainer
                  : states.contains(WidgetState.hovered)
                  ? colors.background
                  : null,
            ),
            columns: [
              for (final column in columns)
                DataColumn(
                  label: Text(
                    column.label.toUpperCase(),
                    style: textTheme.labelLarge?.copyWith(
                      color: colors.textSecondary,
                      fontWeight: FontWeight.w700,
                      letterSpacing: AppSpacing.labelLetterSpacing,
                    ),
                  ),
                ),
            ],
            rows: [
              for (final row in rows)
                DataRow(
                  selected: isSelected?.call(row) ?? false,
                  onSelectChanged: onRowTap == null
                      ? null
                      : (_) => onRowTap!(row),
                  cells: [
                    for (final column in columns) DataCell(column.cell(row)),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _footer(BuildContext context) {
    final first = (page - 1) * pageSize + 1;
    final last = min(page * pageSize, totalCount);
    final pages = _pageCount;
    final end = min(pages, max(page + _visiblePages ~/ 2, _visiblePages));
    final start = max(1, end - _visiblePages + 1);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Prikazano $first–$last od $totalCount',
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: context.srColors.textSecondary),
            ),
          ),
          _PageButton(
            tooltip: 'Prethodna stranica',
            onPressed: page > 1 && !loading
                ? () => onPageChanged(page - 1)
                : null,
            child: const Icon(Icons.chevron_left),
          ),
          for (var number = start; number <= end; number++)
            _PageButton(
              selected: number == page,
              onPressed: loading ? null : () => onPageChanged(number),
              child: Text('$number'),
            ),
          _PageButton(
            tooltip: 'Sljedeća stranica',
            onPressed: page < pages && !loading
                ? () => onPageChanged(page + 1)
                : null,
            child: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }
}

class _PageButton extends StatelessWidget {
  const _PageButton({
    required this.onPressed,
    required this.child,
    this.selected = false,
    this.tooltip,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final bool selected;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    const size = Size.square(AppSpacing.buttonHeight);
    final button = selected
        ? FilledButton(
            onPressed: null,
            // Trenutna stranica nema akciju, ali ostaje u punoj boji teme.
            style: FilledButton.styleFrom(
              minimumSize: size,
              padding: EdgeInsets.zero,
              disabledBackgroundColor: context.srColors.primary,
              disabledForegroundColor: context.srColors.onPrimary,
            ),
            child: child,
          )
        : OutlinedButton(
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              minimumSize: size,
              padding: EdgeInsets.zero,
              side: BorderSide(color: context.srColors.border),
            ),
            child: child,
          );
    final padded = Padding(
      padding: const EdgeInsets.only(left: AppSpacing.sm),
      child: button,
    );
    final text = tooltip;
    return text == null ? padded : Tooltip(message: text, child: padded);
  }
}
