import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import 'features/auth/presentation/login_page.dart';
import 'features/courts/presentation/court_list_view.dart';
import 'features/dashboard/presentation/dashboard_page.dart';
import 'features/facilities/presentation/facility_list_page.dart';
import 'features/reference_data/presentation/reference_data_page.dart';
import 'features/reference_data/presentation/reference_definitions.dart';
import 'features/reference_data/presentation/reference_list_page.dart';
import 'features/reports/presentation/reports_page.dart';
import 'features/reservations/presentation/reservation_list_page.dart';
import 'features/schedule/presentation/schedule_blocks_page.dart';
import 'features/users/presentation/user_list_page.dart';
import 'shell/admin_shell.dart';
import 'shell/navigation_items.dart';

const String loginPath = '/login';

final routerProvider = Provider<GoRouter>((ref) {
  bool isLoggedIn() => ref.read(authControllerProvider).value != null;

  // Router se ne gradi ponovo kad se prijava promijeni; samo ponovo računa redirect.
  final authChanges = ValueNotifier<bool>(isLoggedIn());
  ref.listen(
    authControllerProvider,
    (_, _) => authChanges.value = isLoggedIn(),
  );

  final router = GoRouter(
    initialLocation: navigationItems.first.path,
    refreshListenable: authChanges,
    redirect: (context, state) => authRedirect(
      isLoggedIn: isLoggedIn(),
      location: state.uri.path,
      publicPaths: const {loginPath},
      loginPath: loginPath,
      homePath: navigationItems.first.path,
    ),
    routes: [
      GoRoute(
        path: loginPath,
        pageBuilder: (context, state) =>
            const NoTransitionPage(child: LoginPage()),
      ),
      ShellRoute(
        builder: (context, state, child) =>
            AdminShell(location: state.uri.path, child: child),
        routes: [
          for (final item in navigationItems)
            GoRoute(
              path: item.path,
              pageBuilder: (context, state) => NoTransitionPage(
                child: _pageFor(item, state.uri.queryParameters),
              ),
            ),
        ],
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    authChanges.dispose();
  });
  return router;
});

/// Ekran stavke menija.
/// [query] nosi predfiltriranje iz linka (rezervacije iz dijaloga blokade i s dashboarda).
Widget _pageFor(NavigationItem item, Map<String, String> query) =>
    switch (item.path) {
      dashboardPath => const DashboardPage(),
      facilitiesPath => const FacilityListPage(),
      courtsPath => const CourtListView(),
      schedulePath => const ScheduleBlocksPage(),
      reservationsPath => ReservationListPage.fromQuery(query),
      usersPath => const UserListPage(),
      citiesPath => ReferenceListPage(definition: citiesDefinition),
      sportsPath => ReferenceListPage(definition: sportsDefinition),
      referenceDataPath => const ReferenceDataPage(),
      reportsPath => const ReportsPage(),
      _ => throw StateError('Stavka menija bez ekrana: ${item.path}'),
    };
