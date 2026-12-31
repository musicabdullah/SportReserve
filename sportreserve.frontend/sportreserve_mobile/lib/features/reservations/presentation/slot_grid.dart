import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../data/court_slot.dart';

/// Legenda stanja termina; uvijek je vidljiva, jer objašnjava zašto se termin ne može izabrati.
class SlotLegend extends StatelessWidget {
  const SlotLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    return Wrap(
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.xs,
      children: [
        _item(context, 'Slobodan', colors.surface, colors.primary),
        _item(
          context,
          'Zauzet',
          colors.neutralContainer,
          colors.neutralContainer,
        ),
        _item(
          context,
          'Blokiran',
          colors.warningContainer,
          colors.onWarningContainer,
        ),
        _item(context, 'Odabran', colors.primary, colors.primary),
      ],
    );
  }

  Widget _item(BuildContext context, String label, Color fill, Color border) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.xs,
      children: [
        Container(
          width: AppSpacing.lg,
          height: AppSpacing.lg,
          decoration: BoxDecoration(
            color: fill,
            border: Border.all(color: border),
            borderRadius: BorderRadius.circular(AppSpacing.xs),
          ),
        ),
        Text(label, style: Theme.of(context).textTheme.bodyMedium),
      ],
    );
  }
}

/// Termini jednog dana u tri kolone. Izabrati se može samo slobodan termin.
class SlotGrid extends StatelessWidget {
  const SlotGrid({
    super.key,
    required this.slots,
    required this.selected,
    required this.onSelected,
  });

  final List<CourtSlot> slots;
  final CourtSlot? selected;
  final ValueChanged<CourtSlot> onSelected;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisExtent: AppSpacing.buttonHeight,
        mainAxisSpacing: AppSpacing.md,
        crossAxisSpacing: AppSpacing.md,
      ),
      itemCount: slots.length,
      itemBuilder: (context, index) {
        final slot = slots[index];
        return _SlotTile(
          slot: slot,
          isSelected: slot == selected,
          onTap: slot.status == SlotStatus.free ? () => onSelected(slot) : null,
        );
      },
    );
  }
}

class _SlotTile extends StatelessWidget {
  const _SlotTile({
    required this.slot,
    required this.isSelected,
    required this.onTap,
  });

  final CourtSlot slot;
  final bool isSelected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    final (background, foreground, border) = isSelected
        ? (colors.primary, colors.onPrimary, colors.primary)
        : switch (slot.status) {
            SlotStatus.free => (colors.surface, colors.primary, colors.primary),
            SlotStatus.booked => (
              colors.neutralContainer,
              colors.onNeutralContainer,
              colors.neutralContainer,
            ),
            SlotStatus.blocked => (
              colors.warningContainer,
              colors.onWarningContainer,
              colors.onWarningContainer,
            ),
          };
    final time = DateFormatter.time(slot.startUtc);
    final label = Center(
      child: Text(
        time,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          color: foreground,
          fontWeight: FontWeight.w700,
          decoration: slot.status == SlotStatus.booked
              ? TextDecoration.lineThrough
              : null,
          decorationColor: foreground,
        ),
      ),
    );

    // Stanje se izgovara i čitaču ekrana, jer ga inače nose samo boja i šrafura.
    return Semantics(
      button: true,
      enabled: onTap != null,
      selected: isSelected,
      label: '$time, ${isSelected ? 'odabran' : slot.status.label}',
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: background,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
          side: BorderSide(color: border),
        ),
        child: InkWell(
          onTap: onTap,
          overlayColor: WidgetStatePropertyAll(
            isSelected ? colors.primaryHover : colors.background,
          ),
          child: slot.status == SlotStatus.blocked
              ? CustomPaint(
                  painter: _HatchPainter(
                    // Pruga je svjetlija od pozadine, da tekst zadrži kontrast od 4,5:1.
                    Color.lerp(colors.warningContainer, colors.surface, 0.6)!,
                  ),
                  child: label,
                )
              : label,
        ),
      ),
    );
  }
}

/// Kose pruge blokiranog termina.
class _HatchPainter extends CustomPainter {
  const _HatchPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = AppSpacing.xs;
    for (var x = -size.height; x < size.width; x += AppSpacing.md) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x + size.height, size.height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_HatchPainter oldDelegate) => oldDelegate.color != color;
}
