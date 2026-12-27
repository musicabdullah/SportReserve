import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

// WCAG 2.x: relativna luminansa i omjer kontrasta.
double _luminance(Color color) {
  double channel(double c) =>
      c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(color.r) +
      0.7152 * channel(color.g) +
      0.0722 * channel(color.b);
}

double contrastRatio(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  return (max(la, lb) + 0.05) / (min(la, lb) + 0.05);
}

void main() {
  const c = SrColors.light;
  final pairs = <String, (Color, Color)>{
    'textPrimary na background': (c.textPrimary, c.background),
    'textPrimary na surface': (c.textPrimary, c.surface),
    'textSecondary na background': (c.textSecondary, c.background),
    'textSecondary na surface': (c.textSecondary, c.surface),
    'onPrimary na primary': (c.onPrimary, c.primary),
    'primary na surface': (c.primary, c.surface),
    'onPrimary na primaryHover': (c.onPrimary, c.primaryHover),
    'primary na background (hover obrisa dugmeta)': (c.primary, c.background),
    'textSecondary na background (hover taba)': (c.textSecondary, c.background),
    'onSidebar na hoveru sidebara': (c.onSidebar, c.textPrimary),
    'onSidebar na sidebar': (c.onSidebar, c.sidebar),
    'sidebarGroup na sidebar': (c.sidebarGroup, c.sidebar),
    'primaryAccent na sidebar': (c.primaryAccent, c.sidebar),
    'success pilula': (c.onSuccessContainer, c.successContainer),
    'neutral pilula': (c.onNeutralContainer, c.neutralContainer),
    'warning pilula': (c.onWarningContainer, c.warningContainer),
    'danger pilula': (c.onDangerContainer, c.dangerContainer),
    'danger na surface': (c.danger, c.surface),
    'odabrani tab: primary na successContainer': (
      c.primary,
      c.successContainer,
    ),
  };

  test('poznat omjer: crno na bijelom je 21:1', () {
    expect(
      contrastRatio(const Color(0xFF000000), const Color(0xFFFFFFFF)),
      closeTo(21, 0.01),
    );
  });

  for (final entry in pairs.entries) {
    test('${entry.key} ima kontrast najmanje 4,5:1', () {
      final (foreground, background) = entry.value;
      expect(contrastRatio(foreground, background), greaterThanOrEqualTo(4.5));
    });
  }

  for (final color in StatusColors.palette) {
    test('inicijali objekta na ${StatusColors.toHex(color)} imaju kontrast '
        'najmanje 4,5:1', () {
      expect(contrastRatio(c.onPrimary, color), greaterThanOrEqualTo(4.5));
    });

    test('pilula statusa ${StatusColors.toHex(color)} ima kontrast najmanje '
        '4,5:1', () {
      expect(
        contrastRatio(
          StatusChip.shadeOf(color, c.textPrimary),
          StatusChip.tintOf(color, c.surface),
        ),
        greaterThanOrEqualTo(4.5),
      );
    });
  }

  test('tema nosi SrColors i boje ColorScheme-a iz tokena', () {
    final theme = AppTheme.light();
    expect(theme.extension<SrColors>(), same(c));
    expect(theme.colorScheme.primary, c.primary);
    expect(theme.scaffoldBackgroundColor, c.background);
  });

  test('hover i pritisak koriste pune boje, bez providnosti', () {
    final theme = AppTheme.light();
    final overlays = <WidgetStateProperty<Color?>?>[
      theme.filledButtonTheme.style?.overlayColor,
      theme.outlinedButtonTheme.style?.overlayColor,
      theme.navigationBarTheme.overlayColor,
    ];
    for (final overlay in overlays) {
      for (final state in [
        WidgetState.hovered,
        WidgetState.pressed,
        WidgetState.focused,
      ]) {
        expect(overlay?.resolve({state})?.a, 1.0, reason: '$state');
      }
    }
    expect(theme.splashFactory, NoSplash.splashFactory);
  });
}
