import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

/// Posljednje kreirane rezervacije (mockup 01). Klik na red otvara rezervaciju.
class RecentReservations extends StatelessWidget {
  const RecentReservations({
    super.key,
    required this.reservations,
    required this.onTap,
  });

  static const List<String> _columns = [
    'Broj',
    'Termin',
    'Objekat / teren',
    'Korisnik',
    'Status',
  ];

  final List<Reservation> reservations;
  final ValueChanged<Reservation> onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Text(
              'Posljednje rezervacije',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (reservations.isEmpty)
            const EmptyState(message: 'Još nema potvrđenih rezervacija.')
          else
            _table(colors),
        ],
      ),
    );
  }

  Widget _table(SrColors colors) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: constraints.maxWidth),
        child: DataTable(
          headingRowColor: WidgetStatePropertyAll(colors.background),
          dividerThickness: 1,
          showCheckboxColumn: false,
          columnSpacing: AppSpacing.lg,
          dataRowColor: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.hovered) ? colors.background : null,
          ),
          columns: [
            for (final column in _columns)
              DataColumn(label: FieldLabel(column)),
          ],
          rows: [
            for (final reservation in reservations)
              DataRow(
                onSelectChanged: (_) => onTap(reservation),
                cells: [
                  DataCell(
                    Text(
                      reservation.reservationNumber,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  DataCell(
                    Text(
                      reservationTerm(reservation.startUtc, reservation.endUtc),
                    ),
                  ),
                  DataCell(
                    Text(
                      '${reservation.sportsFacilityName} · '
                      '${reservation.courtName}',
                    ),
                  ),
                  DataCell(Text(reservation.userFullName)),
                  DataCell(
                    StatusChip.colored(
                      label: reservation.statusName,
                      color: StatusColors.fromHex(reservation.statusColor),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    ),
  );
}
