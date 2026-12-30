import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import 'navigation_items.dart';
import 'sidebar.dart';

/// Okvir desktop aplikacije: meni lijevo, naslov stranice gore, sadržaj ispod.
class AdminShell extends StatelessWidget {
  const AdminShell({super.key, required this.uri, required this.child});

  final Uri uri;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    final current = navigationItemFor(uri.path);
    final back = backItemFor(uri);

    return Scaffold(
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Sidebar(selected: current),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.surface,
                    border: Border(bottom: BorderSide(color: colors.border)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xxl,
                      vertical: AppSpacing.xl,
                    ),
                    child: Row(
                      children: [
                        if (back != null) ...[
                          TextButton.icon(
                            onPressed: () => context.go(back.path),
                            icon: const Icon(Icons.arrow_back),
                            label: Text('Nazad na ${back.title}'),
                          ),
                          const SizedBox(width: AppSpacing.lg),
                        ],
                        Expanded(
                          child: Text(
                            current.title,
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(
                                  color: colors.textPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                        const _AccountMenu(),
                      ],
                    ),
                  ),
                ),
                Expanded(child: child),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "Administrator | Odjava" u gornjem desnom uglu, kao na mockupu.
class _AccountMenu extends ConsumerWidget {
  const _AccountMenu();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.srColors;
    final textTheme = Theme.of(context).textTheme;
    final user = ref.watch(authControllerProvider).value?.user;
    if (user == null) return const SizedBox.shrink();

    return Row(
      children: [
        Tooltip(
          message: user.fullName,
          child: Text(
            user.role,
            style: textTheme.bodyMedium?.copyWith(color: colors.textSecondary),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          child: Text(
            '|',
            style: textTheme.bodyMedium?.copyWith(color: colors.textSecondary),
          ),
        ),
        TextButton.icon(
          onPressed: () => ref.read(authControllerProvider.notifier).logout(),
          icon: const Icon(Icons.logout),
          label: const Text('Odjava'),
        ),
      ],
    );
  }
}
