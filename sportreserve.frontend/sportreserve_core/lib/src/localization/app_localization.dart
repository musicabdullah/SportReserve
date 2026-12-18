import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Jezik obje aplikacije.
const Locale appLocale = Locale('bs');
const String appLocaleName = 'bs';

const List<LocalizationsDelegate<dynamic>> appLocalizationsDelegates =
    GlobalMaterialLocalizations.delegates;

/// Učita formate datuma i brojeva za `bs`. Poziva se u `main` prije `runApp`.
Future<void> initializeAppFormatting() async {
  await initializeDateFormatting(appLocaleName);
  Intl.defaultLocale = appLocaleName;
}
