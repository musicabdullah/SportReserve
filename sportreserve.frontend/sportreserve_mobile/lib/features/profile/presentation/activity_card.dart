import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../data/user_activity.dart';

/// Stavka historije: šta se desilo i kada, na kojem terenu i za koji termin.
class ActivityCard extends StatelessWidget {
  const ActivityCard({super.key, required this.activity, required this.onTap});

  final UserActivity activity;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    final textTheme = Theme.of(context).textTheme;
    final secondary = textTheme.bodyMedium?.copyWith(
      color: colors.textSecondary,
    );
    final (icon, color) = switch (activity.type) {
      UserActivityType.created => (Icons.event_available, colors.primary),
      UserActivityType.cancelled => (Icons.event_busy, colors.danger),
      UserActivityType.completed => (
        Icons.check_circle_outline,
        colors.textSecondary,
      ),
    };
    final reason = activity.reason;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Icon(icon, color: color),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      activity.type.label,
                      style: textTheme.titleMedium?.copyWith(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      DateFormatter.dateTime(activity.occurredAt),
                      style: secondary,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '${activity.sportsFacilityName} · ${activity.courtName}',
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                    Text(
                      '${activity.sportName} · termin '
                      '${DateFormatter.dateTime(activity.startUtc)}',
                      style: secondary,
                    ),
                    if (activity.type == UserActivityType.cancelled &&
                        reason != null)
                      Text('Razlog: $reason', style: secondary),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: colors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
