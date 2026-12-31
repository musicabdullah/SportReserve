import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../features/reference_data/data/reference_api.dart';
import '../features/reference_data/presentation/reference_definition.dart';
import '../features/reference_data/presentation/reference_form_dialog.dart';

/// Stavka padajuće liste: id je vrijednost, a prikazuje se samo naziv (upute §6: bez ID-eva).
typedef LookupOption = ({int id, String name});

/// Najveća stranica koju backend vraća (PagingRules.MaxPageSize): opcije dropdowna i kratke liste u jednom pozivu.
const int lookupPageSize = 100;

/// Opcije za dropdown iz baze: zapisi resursa (šifarnik ili objekti) sortirani kao na backendu, po nazivu.
/// [isActive] `true` za forme (bira se samo aktivno), `null` za filtere (i neaktivni imaju podatke).
Future<List<LookupOption>> loadLookup(
  ReferenceApi api,
  String resource, {
  bool? isActive,
}) async {
  final page = await api.search(
    resource,
    ReferenceItem.fromJson,
    page: 1,
    pageSize: lookupPageSize,
    isActive: isActive,
  );
  return [for (final item in page.items) (id: item.id, name: item.name)];
}

/// Opcije forme uz trenutnu vrijednost zapisa koja možda više nije aktivna: backend dozvoljava da
/// je izmjena zadrži, a dropdown mora imati izabranu vrijednost među stavkama.
List<LookupOption> withCurrent(
  List<LookupOption> active,
  LookupOption? current,
) => current == null || active.any((option) => option.id == current.id)
    ? active
    : [current, ...active];

/// Preduslov forme (upute §6): bez ijednog aktivnog zapisa šifarnika forma se ne otvara, nego se
/// objasni zašto i ponudi dodavanje iz modala. Vraća opcije za formu, ili `null` kad forma ne ide.
Future<List<LookupOption>?> requireOptions(
  BuildContext context, {
  required List<LookupOption> options,
  required ReferenceDefinition definition,
  required String title,
  required String message,
}) async {
  if (options.isNotEmpty) return options;
  final add = await showConfirmDialog(
    context,
    title: title,
    message: message,
    confirmLabel: 'Dodaj ${definition.entityLabel.toLowerCase()}',
  );
  if (!add || !context.mounted) return null;
  final saved = await addReference(context, definition);
  return saved == null ? null : [saved];
}

/// Novi zapis šifarnika iz modala, bez napuštanja forme. Vraća ga samo ako je aktivan, jer se
/// neaktivan ne može izabrati.
Future<LookupOption?> addReference(
  BuildContext context,
  ReferenceDefinition definition,
) async {
  final saved = await showDialog<ReferenceRecord>(
    context: context,
    builder: (_) => ReferenceFormDialog(definition: definition),
  );
  return saved == null || !saved.isActive
      ? null
      : (id: saved.id, name: saved.name);
}

/// Dropdown povezanog šifarnika u formi, s dugmetom za dodavanje novog zapisa iz modala (upute §6).
class ReferenceDropdown extends StatelessWidget {
  const ReferenceDropdown({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
    required this.requiredMessage,
    required this.definition,
    required this.onAdded,
    this.errorText,
  });

  final String label;
  final List<LookupOption> options;
  final int? value;
  final ValueChanged<int?> onChanged;

  /// Poruka kad ništa nije izabrano, ista kao na backendu ("Grad je obavezan.").
  final String requiredMessage;

  /// Šifarnik čija se forma otvara na "+".
  final ReferenceDefinition definition;

  /// Novi aktivan zapis: pozivalac ga dodaje u opcije i bira.
  final ValueChanged<LookupOption> onAdded;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SrDropdownField<int>(
          // Novi izabrani zapis (poslije "+") mijenja početnu vrijednost polja.
          key: ValueKey('$label-$value'),
          label: label,
          initialValue: value,
          items: [
            for (final option in options)
              DropdownMenuItem(value: option.id, child: Text(option.name)),
          ],
          onChanged: onChanged,
          validator: (id) => id == null ? requiredMessage : null,
          errorText: errorText,
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () async {
              final added = await addReference(context, definition);
              if (added != null) onAdded(added);
            },
            icon: const Icon(Icons.add),
            label: Text('Dodaj ${definition.entityLabel.toLowerCase()}'),
          ),
        ),
      ],
    );
  }
}
