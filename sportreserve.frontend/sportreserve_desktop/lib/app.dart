import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import 'router.dart';

class DesktopApp extends StatelessWidget {
  const DesktopApp({super.key});

  static const String title = 'SportReserve Administracija';

  @override
  Widget build(BuildContext context) {
    return const AuthStartGate(title: title, child: _RouterApp());
  }
}

class _RouterApp extends ConsumerWidget {
  const _RouterApp();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: DesktopApp.title,
      theme: AppTheme.light(),
      locale: appLocale,
      supportedLocales: const [appLocale],
      localizationsDelegates: appLocalizationsDelegates,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
