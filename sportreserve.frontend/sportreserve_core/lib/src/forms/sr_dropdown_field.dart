import 'package:material_ui/material_ui.dart';

import '../theme/app_spacing.dart';
import 'field_label.dart';

/// Padajuća lista s labelom iznad polja, u istom obliku kao `SrTextField`.
class SrDropdownField<T> extends StatelessWidget {
  const SrDropdownField({
    super.key,
    required this.label,
    required this.items,
    required this.onChanged,
    this.initialValue,
    this.validator,
    this.errorText,
  });

  final String label;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;
  final T? initialValue;
  final FormFieldValidator<T>? validator;

  /// Greška servera za polje (`serverError`), prikazana ispod polja kao kod `SrTextField`.
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(label),
        const SizedBox(height: AppSpacing.sm),
        DropdownButtonFormField<T>(
          // Izbor zauzme širinu polja i skrati se elipsom, pa uzak prozor nema prekoračenja.
          isExpanded: true,
          initialValue: initialValue,
          items: items,
          onChanged: onChanged,
          validator: validator,
          forceErrorText: errorText,
        ),
      ],
    );
  }
}
