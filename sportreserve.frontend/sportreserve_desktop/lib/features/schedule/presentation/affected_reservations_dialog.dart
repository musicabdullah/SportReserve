import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

/// Blokada odbijena zbog aktivnih rezervacija (409, PR-9): poruka backenda i lista rezervacija.
///
/// Vraća `true` kad admin izabere "Otvori rezervacije", da ih otkaže pa ponovo sačuva blokadu.
Future<bool> showAffectedReservationsDialog(
  BuildContext context, {
  required String message,
  required List<AffectedReservation> reservations,
}) async {
  final open = await showDialog<bool>(
    context: context,
    builder: (context) {
      final colors = context.srColors;
      return AlertDialog(
        backgroundColor: colors.surface,
        surfaceTintColor: colors.surface,
        title: Row(
          children: [
            const Expanded(child: Text('Blokada nije sačuvana')),
            IconButton(
              tooltip: 'Zatvori',
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.of(context).pop(false),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSpacing.formMaxWidth),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(message),
                const SizedBox(height: AppSpacing.lg),
                for (final reservation in reservations)
                  _ReservationRow(reservation),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Rezervacija na čekanju se ne otkazuje ručno: korisnik je '
                  'potvrdi ili joj rok sam istekne. U listi rezervacija je '
                  'prikazuje filter statusa.',
                  style: TextStyle(color: colors.textSecondary),
                ),
              ],
            ),
          ),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Zatvori'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(context).pop(true),
            icon: const Icon(Icons.event_note_outlined),
            label: const Text('Otvori rezervacije'),
          ),
        ],
      );
    },
  );
  return open ?? false;
}

class _ReservationRow extends StatelessWidget {
  const _ReservationRow(this.reservation);

  final AffectedReservation reservation;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        children: [
          Icon(Icons.event_busy_outlined, color: colors.danger),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  reservation.reservationNumber,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${reservation.userFullName} · '
                  '${DateFormatter.date(reservation.startUtc)} '
                  '${DateFormatter.time(reservation.startUtc)}–'
                  '${DateFormatter.time(reservation.endUtc)}',
                  style: TextStyle(color: colors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
