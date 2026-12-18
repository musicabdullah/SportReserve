import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'shell/admin_shell.dart';
import 'shell/navigation_items.dart';
import 'shell/placeholder_page.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: navigationItems.first.path,
    routes: [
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
  ref.onDispose(router.dispose);
  return router;
});
