import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

/// Privremena stranica taba s teal zaglavljem dok njen ekran ne bude urađen.
class TabPage extends StatelessWidget {
  const TabPage({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: EmptyState(
        icon: Icons.construction_outlined,
        message: '$title: ekran je u izradi.',
      ),
    );
  }
}
