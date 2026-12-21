import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import 'router.dart';

class MobileApp extends StatelessWidget {
  const MobileApp({super.key});

  static const String title = 'SportReserve';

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
      title: MobileApp.title,
      theme: AppTheme.light(),
      locale: appLocale,
      supportedLocales: const [appLocale],
      localizationsDelegates: appLocalizationsDelegates,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
