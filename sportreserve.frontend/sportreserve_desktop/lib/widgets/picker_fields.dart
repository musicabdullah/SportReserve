import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

/// Datum iz `showDatePicker` (upute §6: datum se bira pickerom), u obliku `SrTextField`.
///
/// Sa [onCleared] polje ima dugme za brisanje izbora (filter bez datuma).
class DatePickerField extends StatelessWidget {
  const DatePickerField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.firstDate,
    required this.lastDate,
    this.hint = 'Izaberite datum',
    this.validator,
    this.errorText,
    this.onCleared,
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime> onChanged;
  final DateTime firstDate;
  final DateTime lastDate;
  final String hint;
  final FormFieldValidator<DateTime>? validator;
  final String? errorText;
  final VoidCallback? onCleared;

  Future<DateTime?> _pick(BuildContext context) {
    // Bez izabranog datuma picker se otvara na današnjem, unutar dozvoljenog raspona.
    final current = value ?? DateUtils.dateOnly(DateTime.now());
    final initial = current.isBefore(firstDate)
        ? firstDate
        : current.isAfter(lastDate)
        ? lastDate
        : current;
    return showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: lastDate,
    );
  }

  @override
  Widget build(BuildContext context) => _PickerField<DateTime>(
    label: label,
    value: value,
    hint: hint,
    icon: Icons.calendar_today_outlined,
    format: (_, date) => DateFormatter.date(date),
    pick: _pick,
    onChanged: onChanged,
    validator: validator,
    errorText: errorText,
    onCleared: onCleared,
  );
}

/// Vrijeme iz `showTimePicker` u 24-satnom obliku, u obliku `SrTextField`.
class TimePickerField extends StatelessWidget {
  const TimePickerField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.hint = 'Izaberite vrijeme',
    this.initialTime = const TimeOfDay(hour: 8, minute: 0),
    this.validator,
    this.errorText,
  });

  final String label;
  final TimeOfDay? value;
  final ValueChanged<TimeOfDay> onChanged;
  final String hint;

  /// Vrijeme na kojem se picker otvara dok polje nema vrijednost.
  final TimeOfDay initialTime;
  final FormFieldValidator<TimeOfDay>? validator;
  final String? errorText;

  Future<TimeOfDay?> _pick(BuildContext context) => showTimePicker(
    context: context,
    initialTime: value ?? initialTime,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
      child: child!,
    ),
  );

  @override
  Widget build(BuildContext context) => _PickerField<TimeOfDay>(
    label: label,
    value: value,
    hint: hint,
    icon: Icons.schedule_outlined,
    format: (context, time) =>
        MaterialLocalizations.of(context)
            .formatTimeOfDay(time, alwaysUse24HourFormat: true),
    pick: _pick,
    onChanged: onChanged,
    validator: validator,
    errorText: errorText,
  );
}

class _PickerField<T> extends StatelessWidget {
  const _PickerField({
    required this.label,
    required this.value,
    required this.hint,
    required this.icon,
    required this.format,
    required this.pick,
    required this.onChanged,
    this.validator,
    this.errorText,
    this.onCleared,
  });

  final String label;
  final T? value;
  final String hint;
  final IconData icon;
  final String Function(BuildContext context, T value) format;
  final Future<T?> Function(BuildContext context) pick;
  final ValueChanged<T> onChanged;
  final FormFieldValidator<T>? validator;
  final String? errorText;
  final VoidCallback? onCleared;

  @override
  Widget build(BuildContext context) {
    final current = value;
    final clear = onCleared;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(label),
        const SizedBox(height: AppSpacing.sm),
        // Ključ po vrijednosti: FormField pamti vrijednost za validator, a vrijednost drži ekran.
        FormField<T>(
          key: ValueKey(current),
          initialValue: current,
          validator: validator,
          forceErrorText: errorText,
          autovalidateMode: AutovalidateMode.disabled,
          builder: (field) => MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: () async {
                final picked = await pick(context);
                if (picked != null) onChanged(picked);
              },
              child: InputDecorator(
                isEmpty: current == null,
                decoration: InputDecoration(
                  hintText: hint,
                  errorText: field.errorText,
                  errorMaxLines: 3,
                  suffixIcon: current != null && clear != null
                      ? IconButton(
                          tooltip: 'Obriši',
                          icon: const Icon(Icons.close),
                          onPressed: clear,
                        )
                      : Icon(icon),
                ),
                child: Text(current == null ? '' : format(context, current)),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
