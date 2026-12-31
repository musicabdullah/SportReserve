/// Razmaci u logičkim pikselima. Ekrani ne pišu brojeve za padding.
class AppSpacing {
  const AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  /// Širina lijevog menija na desktopu.
  static const double sidebarWidth = 280;

  /// Velika ikona u praznom stanju i stanju greške.
  static const double iconLarge = 48;

  /// Visina glavnog dugmeta forme.
  static const double buttonHeight = 48;

  /// Razmak slova u labelama velikim slovima (labele polja, grupe menija).
  static const double labelLetterSpacing = 1.2;

  /// Najveća širina samostalne forme (prijava, registracija, reset).
  static const double formMaxWidth = 440;
}

/// Zaobljenja uglova.
class AppRadius {
  const AppRadius._();

  static const double button = 8;
  static const double card = 12;
  static const double chip = 999;
}
