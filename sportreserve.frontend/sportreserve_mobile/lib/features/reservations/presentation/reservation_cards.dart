import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

/// Broj rezervacije i status, na vrhu detalja i ekrana uspjeha.
class ReservationNumberCard extends StatelessWidget {
  const ReservationNumberCard({super.key, required this.reservation});

  final ReservationDetails reservation;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    final textTheme = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Broj rezervacije',
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                  Text(
                    reservation.reservationNumber,
                    style: textTheme.titleLarge?.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            StatusChip.colored(
              label: reservation.statusName,
              color: StatusColors.fromHex(reservation.statusColor),
            ),
          ],
        ),
      ),
    );
  }
}

/// Podaci rezervacije u dvije kolone, s linijom između redova.
class ReservationInfoCard extends StatelessWidget {
  const ReservationInfoCard({super.key, this.title, required this.rows});

  final String? title;
  final List<ReservationInfoRow> rows;

  @override
  Widget build(BuildContext context) {
    final title = this.title;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null)
              Text(
                title,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: context.srColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            for (final (index, row) in rows.indexed) ...[
              if (index > 0 || title != null)
                const Divider(height: AppSpacing.xl),
              row,
            ],
          ],
        ),
      ),
    );
  }
}

class ReservationInfoRow extends StatelessWidget {
  const ReservationInfoRow({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    final style = Theme.of(context).textTheme.bodyLarge;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: style?.copyWith(color: colors.textSecondary)),
        const SizedBox(width: AppSpacing.lg),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: style?.copyWith(
              color: valueColor ?? colors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
