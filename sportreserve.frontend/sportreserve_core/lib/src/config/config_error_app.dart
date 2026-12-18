import 'package:material_ui/material_ui.dart';

import '../localization/app_localization.dart';
import '../theme/app_theme.dart';
import '../widgets/error_state.dart';

/// Pokreće se umjesto aplikacije kad konfiguracija nije ispravna.
class ConfigErrorApp extends StatelessWidget {
  const ConfigErrorApp({super.key, required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: title,
      theme: AppTheme.light(),
      locale: appLocale,
      supportedLocales: const [appLocale],
      localizationsDelegates: appLocalizationsDelegates,
      home: Scaffold(body: ErrorState(message: message)),
    );
  }
}
