import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import 'features/auth/presentation/login_page.dart';
import 'shell/admin_shell.dart';
import 'shell/navigation_items.dart';
import 'shell/placeholder_page.dart';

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
              pageBuilder: (context, state) =>
                  NoTransitionPage(child: PlaceholderPage(title: item.title)),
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
