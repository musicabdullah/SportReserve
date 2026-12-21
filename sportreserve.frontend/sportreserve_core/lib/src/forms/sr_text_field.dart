import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_spacing.dart';
import '../theme/sr_colors.dart';
import '../auth/password_reset_rules.dart';
import 'validators.dart';

/// Polje forme: labela iznad polja (velikim slovima), primjer u polju, greška ispod.
///
/// Greška servera za ovo polje ide kroz [forceErrorText], a [onChanged] je briše.
class SrTextField extends StatefulWidget {
  const SrTextField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.helper,
    this.validator,
    this.forceErrorText,
    this.onChanged,
    this.onSubmitted,
    this.obscureText = false,
    this.enabled = true,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.inputFormatters,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final String? helper;
  final FormFieldValidator<String>? validator;
  final String? forceErrorText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// Lozinka: tekst je skriven, a dugme u polju ga prikazuje.
  final bool obscureText;
  final bool enabled;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;

  @override
  State<SrTextField> createState() => _SrTextFieldState();
}

class _SrTextFieldState extends State<SrTextField> {
  late bool _hidden = widget.obscureText;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.label.toUpperCase(),
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: colors.textSecondary,
            fontWeight: FontWeight.w700,
            letterSpacing: AppSpacing.labelLetterSpacing,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        TextFormField(
          controller: widget.controller,
          validator: widget.validator,
          forceErrorText: widget.forceErrorText,
          onChanged: widget.onChanged,
          onFieldSubmitted: widget.onSubmitted,
          obscureText: _hidden,
          enabled: widget.enabled,
          keyboardType: widget.keyboardType,
          textInputAction: widget.textInputAction,
          autofillHints: widget.autofillHints,
          inputFormatters: widget.inputFormatters,
          decoration: InputDecoration(
            hintText: widget.hint,
            helperText: widget.helper,
            helperMaxLines: 2,
            errorMaxLines: 3,
            suffixIcon: widget.obscureText
                ? IconButton(
                    tooltip: _hidden ? 'Prikaži lozinku' : 'Sakrij lozinku',
                    icon: Icon(
                      _hidden ? Icons.visibility : Icons.visibility_off,
                    ),
                    onPressed: () => setState(() => _hidden = !_hidden),
                  )
                : null,
          ),
        ),
      ],
    );
  }
}

/// Šestocifreni kod iz emaila: samo cifre, numerička tastatura.
class OtpField extends StatelessWidget {
  const OtpField({
    super.key,
    this.controller,
    this.forceErrorText,
    this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController? controller;
  final String? forceErrorText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    return SrTextField(
      label: 'Kod iz emaila',
      hint: '123456',
      helper:
          'Kod ima ${PasswordResetRules.codeLength} cifara i vrijedi '
          '${PasswordResetRules.codeValidMinutes} minuta.',
      controller: controller,
      validator: Validators.code,
      forceErrorText: forceErrorText,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.next,
      autofillHints: const [AutofillHints.oneTimeCode],
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(PasswordResetRules.codeLength),
      ],
    );
  }
}
