import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import 'app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeAppFormatting();

  final configError = AppConfig.validate();
  if (configError != null) {
    runApp(ConfigErrorApp(title: DesktopApp.title, message: configError));
    return;
  }

  runApp(
    ProviderScope(
      overrides: [clientAppProvider.overrideWithValue(ClientApp.desktop)],
      child: const DesktopApp(),
    ),
  );
}
