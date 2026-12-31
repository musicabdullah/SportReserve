import 'package:flutter_test/flutter_test.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

void main() {
  test('hex se čita i piše u obliku #RRGGBB', () {
    expect(StatusColors.toHex(StatusColors.fromHex('#c2410c')), '#C2410C');
    expect(StatusColors.toHex(StatusColors.fromHex('#0000FF')), '#0000FF');
  });

  test('paleta sadrži boje sistemskih statusa iz seeda i nema duplikata', () {
    final hexes = StatusColors.palette.map(StatusColors.toHex).toList();
    // ReferenceSeed: Na čekanju, Potvrđena, Završena, Otkazana, dodatni status.
    for (final seeded in [
      '#C2410C',
      '#15803D',
      '#475569',
      '#B91C1C',
      '#1D4ED8',
    ]) {
      expect(hexes, contains(seeded));
    }
    expect(hexes.toSet().length, hexes.length);
  });
}
