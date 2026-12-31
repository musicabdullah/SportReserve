import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

/// Traka datuma za izbor dana, u vodoravnoj listi.
class DateStrip extends StatelessWidget {
  const DateStrip({
    super.key,
    required this.dates,
    required this.selected,
    required this.onChanged,
  });

  static const double _dayWidth = 56;

  final List<DateTime> dates;
  final DateTime selected;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Row(
        spacing: AppSpacing.sm,
        children: [for (final date in dates) _day(context, date)],
      ),
    );
  }

  Widget _day(BuildContext context, DateTime date) {
    final colors = context.srColors;
    final textTheme = Theme.of(context).textTheme;
    final isSelected = date == selected;
    return Semantics(
      key: ValueKey(date),
      selected: isSelected,
      child: Material(
        color: isSelected ? colors.primary : colors.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: isSelected ? colors.primary : colors.border),
        ),
        child: InkWell(
          onTap: () => onChanged(date),
          overlayColor: WidgetStatePropertyAll(
            isSelected ? colors.primaryHover : colors.background,
          ),
          child: SizedBox(
            width: _dayWidth,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Column(
                children: [
                  Text(
                    DateFormatter.weekdayShort(date),
                    style: textTheme.bodyMedium?.copyWith(
                      color: isSelected
                          ? colors.onPrimary
                          : colors.textSecondary,
                    ),
                  ),
                  Text(
                    '${date.day}',
                    style: textTheme.titleMedium?.copyWith(
                      color: isSelected ? colors.onPrimary : colors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
