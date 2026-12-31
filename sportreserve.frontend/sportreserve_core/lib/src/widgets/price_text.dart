import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../localization/app_localization.dart';

/// Cijena u KM s dvije decimale, npr. `60,00 KM`.
class PriceText extends StatelessWidget {
  const PriceText(this.amount, {super.key, this.style});

  final num amount;
  final TextStyle? style;

  static String format(num amount) =>
      '${NumberFormat('#,##0.00', appLocaleName).format(amount)} KM';

  @override
  Widget build(BuildContext context) => Text(format(amount), style: style);
}
