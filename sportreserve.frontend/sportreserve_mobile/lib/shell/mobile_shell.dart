import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../route_paths.dart';

class MobileTab {
  const MobileTab(this.title, this.path, this.icon);

  final String title;
  final String path;
  final IconData icon;
}

/// Donja navigacija. Iz ove liste se grade i tabovi i rute.
const List<MobileTab> mobileTabs = [
  MobileTab('Objekti', facilitiesPath, Icons.sports_soccer),
  MobileTab('Rezervacije', reservationsPath, Icons.event_note),
  MobileTab('Profil', profilePath, Icons.person),
];

class MobileShell extends StatelessWidget {
  const MobileShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (index) => navigationShell.goBranch(
          index,
          initialLocation: index == navigationShell.currentIndex,
        ),
        destinations: [
          for (final tab in mobileTabs)
            NavigationDestination(icon: Icon(tab.icon), label: tab.title),
        ],
      ),
    );
  }
}
