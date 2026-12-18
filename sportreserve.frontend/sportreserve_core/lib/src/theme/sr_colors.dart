import 'package:material_ui/material_ui.dart';

/// Boje iz mockupa prijave koje nisu dio [ColorScheme].
/// Ovo je jedino mjesto u kodu gdje se boja piše kao vrijednost.
@immutable
class SrColors extends ThemeExtension<SrColors> {
  const SrColors({
    required this.primary,
    required this.onPrimary,
    required this.primaryHover,
    required this.primaryAccent,
    required this.sidebar,
    required this.onSidebar,
    required this.sidebarGroup,
    required this.background,
    required this.surface,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.successContainer,
    required this.onSuccessContainer,
    required this.neutralContainer,
    required this.onNeutralContainer,
    required this.warningContainer,
    required this.onWarningContainer,
    required this.danger,
    required this.dangerContainer,
    required this.onDangerContainer,
  });

  static const SrColors light = SrColors(
    primary: Color(0xFF0F766E),
    onPrimary: Color(0xFFFFFFFF),
    primaryHover: Color(0xFF115E59),
    primaryAccent: Color(0xFF2DD4BF),
    sidebar: Color(0xFF1E293B),
    onSidebar: Color(0xFFFFFFFF),
    sidebarGroup: Color(0xFF94A3B8),
    background: Color(0xFFF1F5F9),
    surface: Color(0xFFFFFFFF),
    border: Color(0xFFE2E8F0),
    textPrimary: Color(0xFF0F172A),
    textSecondary: Color(0xFF475569),
    successContainer: Color(0xFFDCFCE7),
    onSuccessContainer: Color(0xFF15803D),
    neutralContainer: Color(0xFFE2E8F0),
    onNeutralContainer: Color(0xFF475569),
    warningContainer: Color(0xFFFFEDD5),
    onWarningContainer: Color(0xFFC2410C),
    danger: Color(0xFFDC2626),
    dangerContainer: Color(0xFFFEE2E2),
    onDangerContainer: Color(0xFFB91C1C),
  );

  final Color primary;
  final Color onPrimary;

  /// Puna boja za hover i pritisak na teal površini (umjesto providnog sloja).
  final Color primaryHover;
  final Color primaryAccent;
  final Color sidebar;
  final Color onSidebar;
  final Color sidebarGroup;
  final Color background;
  final Color surface;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color successContainer;
  final Color onSuccessContainer;
  final Color neutralContainer;
  final Color onNeutralContainer;
  final Color warningContainer;
  final Color onWarningContainer;
  final Color danger;
  final Color dangerContainer;
  final Color onDangerContainer;

  // Tema je jedna i ne mijenja se u radu, pa copyWith i lerp vraćaju istu paletu.
  @override
  SrColors copyWith() => this;

  @override
  SrColors lerp(ThemeExtension<SrColors>? other, double t) => this;
}

extension SrColorsContext on BuildContext {
  SrColors get srColors => Theme.of(this).extension<SrColors>()!;
}
