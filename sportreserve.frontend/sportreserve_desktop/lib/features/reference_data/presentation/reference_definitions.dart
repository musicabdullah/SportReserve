import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../../widgets/paged_data_table.dart';
import 'reference_definition.dart';

// Razlozi su doslovno poruke backenda (RoleService, ReservationStatusService), pa korisnik
// vidi isto objašnjenje i u tooltipu i kad bi zahtjev ipak stigao do servera.

final citiesDefinition = ReferenceDefinition<City>(
  resource: 'cities',
  listTitle: 'Lista gradova',
  tabTitle: 'Gradovi',
  entityLabel: 'Grad',
  feminine: false,
  fromJson: City.fromJson,
  fields: const {ReferenceField.postalCode},
  extraColumns: [
    PagedColumn('Poštanski broj', (city) => Text(city.postalCode)),
  ],
);

final sportsDefinition = ReferenceDefinition<Sport>(
  resource: 'sports',
  listTitle: 'Lista sportova',
  tabTitle: 'Sportovi',
  entityLabel: 'Sport',
  feminine: false,
  fromJson: Sport.fromJson,
  fields: const {ReferenceField.description},
  extraColumns: [
    PagedColumn('Opis', (sport) => DescriptionCell(sport.description)),
  ],
);

final surfaceTypesDefinition = ReferenceDefinition<ReferenceItem>(
  resource: 'surface-types',
  listTitle: 'Lista vrsta podloge',
  tabTitle: 'Vrste podloge',
  entityLabel: 'Vrsta podloge',
  feminine: true,
  fromJson: ReferenceItem.fromJson,
);

final courtTypesDefinition = ReferenceDefinition<ReferenceItem>(
  resource: 'court-types',
  listTitle: 'Lista tipova terena',
  tabTitle: 'Tipovi terena',
  entityLabel: 'Tip terena',
  feminine: false,
  fromJson: ReferenceItem.fromJson,
);

final reservationStatusesDefinition = ReferenceDefinition<ReservationStatus>(
  resource: 'reservation-statuses',
  listTitle: 'Lista statusa rezervacija',
  tabTitle: 'Statusi rezervacija',
  entityLabel: 'Status rezervacije',
  feminine: false,
  fromJson: ReservationStatus.fromJson,
  fields: const {
    ReferenceField.description,
    ReferenceField.color,
    ReferenceField.countsTowardsValue,
  },
  extraColumns: [
    PagedColumn('Opis', (status) => DescriptionCell(status.description)),
    PagedColumn('Boja', (status) => ColorCell(status.color)),
    PagedColumn(
      'Uračunava se',
      (status) => Text(status.countsTowardsValue ? 'Da' : 'Ne'),
    ),
    PagedColumn('Sistemski', (status) => Text(status.isSystem ? 'Da' : 'Ne')),
  ],
  deactivateLock: (status) =>
      status.isSystem ? 'Sistemski status se ne može deaktivirati.' : null,
  deleteLock: (status) =>
      status.isSystem ? 'Sistemski status se ne može obrisati.' : null,
  countsTowardsValueLock: (status) => status.isCancelled
      ? 'Status otkazane rezervacije se ne može uračunati u vrijednost.'
      : null,
);

final cancellationReasonsDefinition = ReferenceDefinition<ReferenceItem>(
  resource: 'cancellation-reasons',
  listTitle: 'Lista razloga otkazivanja',
  tabTitle: 'Razlozi otkazivanja',
  entityLabel: 'Razlog otkazivanja',
  feminine: false,
  fromJson: ReferenceItem.fromJson,
);

final blockReasonsDefinition = ReferenceDefinition<ReferenceItem>(
  resource: 'block-reasons',
  listTitle: 'Lista razloga blokade',
  tabTitle: 'Razlozi blokade',
  entityLabel: 'Razlog blokade',
  feminine: false,
  fromJson: ReferenceItem.fromJson,
);

final rolesDefinition = ReferenceDefinition<Role>(
  resource: 'roles',
  listTitle: 'Lista rola',
  tabTitle: 'Role',
  entityLabel: 'Rola',
  feminine: true,
  fromJson: Role.fromJson,
  extraColumns: [
    PagedColumn('Sistemska', (role) => Text(role.isSystem ? 'Da' : 'Ne')),
  ],
  // Sistemskoj roli se ne mijenja ni naziv ni status, pa forma nema šta sačuvati.
  editLock: (role) =>
      role.isSystem ? 'Sistemskoj roli se ne može promijeniti naziv.' : null,
  deactivateLock: (role) =>
      role.isSystem ? 'Sistemska rola se ne može deaktivirati.' : null,
  deleteLock: (role) =>
      role.isSystem ? 'Sistemska rola se ne može obrisati.' : null,
);

/// Opis u jednom redu; cijeli tekst je u tooltipu.
class DescriptionCell extends StatelessWidget {
  const DescriptionCell(this.description, {super.key});

  final String? description;

  @override
  Widget build(BuildContext context) {
    final text = description;
    if (text == null || text.isEmpty) return const Text('—');
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
      child: Tooltip(
        message: text,
        child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );
  }
}

/// Kvadratić u boji statusa i njen zapis `#RRGGBB`.
class ColorCell extends StatelessWidget {
  const ColorCell(this.hex, {super.key});

  final String hex;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: StatusColors.fromHex(hex),
            borderRadius: BorderRadius.circular(AppRadius.button),
          ),
          child: const SizedBox.square(dimension: AppSpacing.lg),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(hex),
      ],
    );
  }
}
