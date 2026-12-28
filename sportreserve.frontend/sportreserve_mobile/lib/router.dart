import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import 'features/auth/presentation/forgot_password_page.dart';
import 'features/auth/presentation/login_page.dart';
import 'features/auth/presentation/register_page.dart';
import 'features/facilities/presentation/facility_details_page.dart';
import 'features/facilities/presentation/facility_list_page.dart';
import 'features/profile/presentation/activity_page.dart';
import 'features/profile/presentation/change_password_page.dart';
import 'features/profile/presentation/edit_profile_page.dart';
import 'features/profile/presentation/profile_page.dart';
import 'features/reservations/presentation/my_reservations_page.dart';
import 'features/reservations/presentation/reservation_details_page.dart';
import 'features/reservations/presentation/slots_page.dart';
import 'route_paths.dart';
import 'shell/mobile_shell.dart';

final routerProvider = Provider<GoRouter>((ref) {
  bool isLoggedIn() => ref.read(authControllerProvider).value != null;

  // Router se ne gradi ponovo kad se prijava promijeni; samo ponovo računa redirect.
  final authChanges = ValueNotifier<bool>(isLoggedIn());
  ref.listen(
    authControllerProvider,
    (_, _) => authChanges.value = isLoggedIn(),
  );

  final router = GoRouter(
    initialLocation: mobileTabs.first.path,
    refreshListenable: authChanges,
    redirect: (context, state) => authRedirect(
      isLoggedIn: isLoggedIn(),
      location: state.uri.path,
      publicPaths: const {loginPath, registerPath, forgotPasswordPath},
      loginPath: loginPath,
      homePath: mobileTabs.first.path,
    ),
    routes: [
      GoRoute(
        path: loginPath,
        // Poruka uspjeha reseta lozinke stiže kao extra.
        builder: (context, state) => LoginPage(notice: state.extra as String?),
      ),
      GoRoute(
        path: registerPath,
        builder: (context, state) => const RegisterPage(),
      ),
      GoRoute(
        path: forgotPasswordPath,
        builder: (context, state) => const ForgotPasswordPage(),
      ),
      // Van donje navigacije, kao na mockupima: otvaraju se preko taba, a Back vraća na njega.
      GoRoute(
        path: '$facilitiesPath/:id',
        builder: (context, state) => FacilityDetailsPage(
          facilityId: int.parse(state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '$facilitiesPath/:id/slots',
        builder: (context, state) => SlotsPage(
          facilityId: int.parse(state.pathParameters['id']!),
          courtId: int.tryParse(state.uri.queryParameters['courtId'] ?? ''),
        ),
      ),
      GoRoute(
        path: '$reservationsPath/:id',
        builder: (context, state) => ReservationDetailsPage(
          reservationId: int.parse(state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: editProfilePath,
        builder: (context, state) => const EditProfilePage(),
      ),
      GoRoute(
        path: changePasswordPath,
        builder: (context, state) => const ChangePasswordPage(),
      ),
      GoRoute(
        path: activityPath,
        builder: (context, state) => const ActivityPage(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            MobileShell(navigationShell: navigationShell),
        branches: [
          for (final tab in mobileTabs)
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: tab.path,
                  builder: (context, state) => switch (tab.path) {
                    facilitiesPath => const FacilityListPage(),
                    reservationsPath => const MyReservationsPage(),
                    _ => const ProfilePage(),
                  },
                ),
              ],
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
