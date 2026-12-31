import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

/// Filter po statusu zapisa; [isActive] je vrijednost query parametra (`null` = svi).
enum StatusFilter {
  all('Svi statusi', null),
  active('Aktivni', true),
  inactive('Neaktivni', false);

  const StatusFilter(this.label, this.isActive);

  final String label;
  final bool? isActive;
}

/// Dodatni filter po povezanom zapisu (grad, sport, objekat): opcije su `(id, naziv)`, a `null` znači sve.
///
/// Ekran pamti izabrani id u [onChanged]; traka odmah zatim pokreće pretragu, kao kod statusa.
class FilterChoice {
  const FilterChoice({
    required this.label,
    required this.allLabel,
    required this.options,
    required this.onChanged,
  });

  final String label;

  /// Prva stavka, bez filtera ("Svi gradovi").
  final String allLabel;
  final List<({int id, String name})> options;
  final ValueChanged<int?> onChanged;
}

/// Filter traka iznad tabele (mockup 02): pretraga, dodatni filteri ([choices]), status i dugme "Traži".
///
/// Pretraga se pokreće dugmetom ili tipkom Enter, a promjena statusa ili dodatnog filtera odmah.
class FilterBar extends StatefulWidget {
  const FilterBar({
    super.key,
    required this.onSearch,
    this.searchHint = 'Naziv…',
    this.choices = const [],
  });

  final void Function(String text, StatusFilter status) onSearch;
  final String searchHint;
  final List<FilterChoice> choices;

  @override
  State<FilterBar> createState() => _FilterBarState();
}

class _FilterBarState extends State<FilterBar> {
  // BaseSearchObject.Fts: najviše 100 znakova.
  static const int _maxSearchLength = 100;

  final _search = TextEditingController();
  StatusFilter _status = StatusFilter.all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _apply() => widget.onSearch(_search.text.trim(), _status);

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              flex: 2,
              child: SrTextField(
                label: 'Pretraga',
                hint: widget.searchHint,
                controller: _search,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _apply(),
                inputFormatters: [
                  LengthLimitingTextInputFormatter(_maxSearchLength),
                ],
              ),
            ),
            for (final choice in widget.choices) ...[
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: SrDropdownField<int?>(
                  label: choice.label,
                  initialValue: null,
                  items: [
                    DropdownMenuItem(child: Text(choice.allLabel)),
                    for (final option in choice.options)
                      DropdownMenuItem(
                        value: option.id,
                        child: Text(option.name),
                      ),
                  ],
                  onChanged: (id) {
                    choice.onChanged(id);
                    _apply();
                  },
                ),
              ),
            ],
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: SrDropdownField<StatusFilter>(
                label: 'Status',
                initialValue: _status,
                items: [
                  for (final status in StatusFilter.values)
                    DropdownMenuItem(value: status, child: Text(status.label)),
                ],
                onChanged: (status) {
                  if (status == null) return;
                  _status = status;
                  _apply();
                },
              ),
            ),
            const SizedBox(width: AppSpacing.lg),
            FilledButton.icon(
              onPressed: _apply,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, AppSpacing.buttonHeight),
              ),
              icon: const Icon(Icons.search),
              label: const Text('Traži'),
            ),
          ],
        ),
      ),
    );
  }
}
