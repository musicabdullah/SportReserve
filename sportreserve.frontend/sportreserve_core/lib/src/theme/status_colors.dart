import 'package:material_ui/material_ui.dart';

/// Boje statusa rezervacije koje administrator može izabrati.
///
/// Prigušene su, bez jarkih tonova (upute §6), a sadrže i boje sistemskih statusa iz seeda.
abstract final class StatusColors {
  static const List<Color> palette = [
    Color(0xFFC2410C),
    Color(0xFF15803D),
    Color(0xFF475569),
    Color(0xFFB91C1C),
    Color(0xFF1D4ED8),
    Color(0xFF0F766E),
    Color(0xFFA16207),
    Color(0xFF6D28D9),
  ];

  /// `#RRGGBB` → boja. Format je već provjerio backend (`ReservationStatusRequest.Color`).
  static Color fromHex(String hex) =>
      Color(0xFF000000 | int.parse(hex.substring(1), radix: 16));

  /// Boja → `#RRGGBB`, velikim slovima.
  static String toHex(Color color) =>
      '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
}
