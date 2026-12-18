import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

/// Privremena stranica stavke menija dok njen ekran ne bude urađen.
class PlaceholderPage extends StatelessWidget {
  const PlaceholderPage({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: Icons.construction_outlined,
      message: '$title: ekran je u izradi.',
    );
  }
}
