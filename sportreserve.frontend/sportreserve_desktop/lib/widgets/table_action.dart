import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

/// Akcija u redu tabele ("Uredi", "Deaktiviraj", "Obriši").
///
/// Sa [disabledReason] akcija je onemogućena, a tooltip objašnjava zašto (upute §6).
/// `onPressed: null` je onemogućava privremeno (npr. dok druga akcija traje).
class TableAction extends StatelessWidget {
  const TableAction({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.destructive = false,
    this.disabledReason,
  });

  static const String inUseReason =
      'Zapis je u upotrebi i ne može se obrisati. '
      'Umjesto toga ga deaktivirajte.';

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool destructive;
  final String? disabledReason;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    final reason = disabledReason;
    final button = TextButton.icon(
      onPressed: reason == null ? onPressed : null,
      style: TextButton.styleFrom(
        foregroundColor: destructive ? colors.danger : colors.primary,
        // Pune boje umjesto providnog Material sloja i providne onemogućene boje.
        disabledForegroundColor: colors.sidebarGroup,
      ).copyWith(overlayColor: WidgetStatePropertyAll(colors.background)),
      icon: Icon(icon),
      label: Text(label),
    );
    return reason == null ? button : Tooltip(message: reason, child: button);
  }
}
