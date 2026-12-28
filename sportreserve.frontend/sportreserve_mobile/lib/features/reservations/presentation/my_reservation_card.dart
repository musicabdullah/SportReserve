import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

/// Stavka liste "Moje rezervacije": datum, objekat, teren, vrijeme i status.
class MyReservationCard extends StatelessWidget {
  const MyReservationCard({
    super.key,
    required this.reservation,
    required this.upcoming,
    required this.onTap,
  });

  final Reservation reservation;

  /// Predstojeća ima istaknut datum.
  final bool upcoming;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    final textTheme = Theme.of(context).textTheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              _DateBox(
                date: reservation.startUtc.toLocal(),
                upcoming: upcoming,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reservation.sportsFacilityName,
                      style: textTheme.titleMedium?.copyWith(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${reservation.courtName} · ${reservation.sportName}',
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                    Text(
                      '${DateFormatter.weekdayShort(reservation.startUtc)} · '
                      '${reservationTime(reservation.startUtc, reservation.endUtc)}',
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: AppSpacing.sm,
                children: [
                  StatusChip.colored(
                    label: reservation.statusName,
                    color: StatusColors.fromHex(reservation.statusColor),
                  ),
                  Icon(Icons.chevron_right, color: colors.textSecondary),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dan i mjesec termina; godina samo kad nije tekuća.
class _DateBox extends StatelessWidget {
  const _DateBox({required this.date, required this.upcoming});

  static const double _width = 52;

  final DateTime date;
  final bool upcoming;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    final textTheme = Theme.of(context).textTheme;
    final secondary = textTheme.labelMedium?.copyWith(
      color: colors.textSecondary,
      fontWeight: FontWeight.w700,
    );
    return Container(
      width: _width,
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      decoration: BoxDecoration(
        color: upcoming ? colors.successContainer : colors.background,
        borderRadius: BorderRadius.circular(AppRadius.button),
      ),
      child: Column(
        children: [
          Text(
            '${date.day}',
            style: textTheme.titleLarge?.copyWith(
              color: upcoming ? colors.primary : colors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(DateFormatter.monthShort(date).toUpperCase(), style: secondary),
          if (date.year != DateTime.now().year)
            Text('${date.year}', style: secondary),
        ],
      ),
    );
  }
}
