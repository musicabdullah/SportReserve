import 'package:material_ui/material_ui.dart';

/// Boja znaka: teal na svijetloj površini, bijela na teal zaglavlju i tamnom meniju.
enum SrLogoVariant { teal, white }

/// Znak SportReserve (bez teksta; naziv aplikacije ispisuje ekran).
class SrLogo extends StatelessWidget {
  const SrLogo({
    super.key,
    required this.height,
    this.variant = SrLogoVariant.teal,
  });

  final double height;
  final SrLogoVariant variant;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/logo/logo_mark_${variant.name}.png',
      package: 'sportreserve_core',
      height: height,
      semanticLabel: 'SportReserve',
    );
  }
}
