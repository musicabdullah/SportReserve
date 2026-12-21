import 'package:sportreserve_core/sportreserve_core.dart';

import '../../../widgets/paged_data_table.dart';

/// Polja forme koja šifarnik ima pored naziva i statusa.
enum ReferenceField { postalCode, description, color, countsTowardsValue }

/// Razlog zbog kojeg akcija nad zapisom nije dozvoljena, ili `null` kad jeste.
typedef ActionLock<T> = String? Function(T record);

/// Opis jednog šifarnika: ruta, tekstovi, dodatna polja i kolone, te akcije koje backend ne dozvoljava.
///
/// Iz ovog opisa `ReferenceListPage` gradi filter traku, tabelu i formu.
class ReferenceDefinition<T extends ReferenceRecord> {
  const ReferenceDefinition({
    required this.resource,
    required this.listTitle,
    required this.tabTitle,
    required this.entityLabel,
    required this.feminine,
    required this.fromJson,
    this.fields = const {},
    this.extraColumns = const [],
    this.editLock,
    this.deactivateLock,
    this.deleteLock,
    this.countsTowardsValueLock,
  });

  /// Ruta API-ja, npr. `cities`.
  final String resource;

  /// Naslov iznad tabele ("Lista gradova").
  final String listTitle;

  /// Naziv taba u ostalim šifarnicima ("Vrste podloge").
  final String tabTitle;

  /// Naziv jednog zapisa u nominativu ("Grad", "Vrsta podloge").
  final String entityLabel;

  /// Ženski rod naziva, za "Nova" i "dodana".
  final bool feminine;

  final T Function(Map<String, dynamic> json) fromJson;
  final Set<ReferenceField> fields;

  /// Kolone između naziva i statusa.
  final List<PagedColumn<T>> extraColumns;

  final ActionLock<T>? editLock;
  final ActionLock<T>? deactivateLock;
  final ActionLock<T>? deleteLock;
  final ActionLock<T>? countsTowardsValueLock;

  /// Natpis dugmeta i naslov forme novog zapisa ("Novi grad", "Nova rola").
  String get newLabel =>
      '${feminine ? 'Nova' : 'Novi'} ${entityLabel.toLowerCase()}';

  /// Pridjev u rodu naziva: "obrisan" → "obrisana" za "Vrsta podloge".
  String gendered(String word) => feminine ? '${word}a' : word;

  /// Poruka uspjeha, npr. "Grad Mostar je dodan.", "Rola Trener je obrisana."
  String successMessage(String name, String verb) =>
      '$entityLabel $name je ${gendered(verb)}.';
}
