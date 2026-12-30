import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../../widgets/entity_form_dialog.dart';
import '../data/reference_api.dart';
import 'reference_definition.dart';

/// Forma za novi zapis ili izmjenu postojećeg ([record]). Na uspjeh se zatvara i vraća sačuvani zapis.
///
/// Izmjena šalje cijeli zapis, pa se snima i kad je promijenjeno samo jedno polje (upute §4).
/// Status (aktivan/neaktivan) bira se samo za novi zapis; izmjena zadržava postojeći.
class ReferenceFormDialog<T extends ReferenceRecord>
    extends ConsumerStatefulWidget {
  const ReferenceFormDialog({super.key, required this.definition, this.record});

  final ReferenceDefinition<T> definition;
  final T? record;

  @override
  ConsumerState<ReferenceFormDialog<T>> createState() =>
      _ReferenceFormDialogState<T>();
}

class _ReferenceFormDialogState<T extends ReferenceRecord>
    extends ConsumerState<ReferenceFormDialog<T>>
    with ApiFormState<ReferenceFormDialog<T>> {
  // Početne vrijednosti su polja requesta postojećeg zapisa.
  late final Map<String, Object?> _initial =
      widget.record?.toRequestJson() ?? const {};

  late final _name = TextEditingController(text: _initial['name'] as String?);
  late final _postalCode = TextEditingController(
    text: _initial['postalCode'] as String?,
  );
  late final _description = TextEditingController(
    text: _initial['description'] as String?,
  );
  late String _color =
      _initial['color'] as String? ??
      StatusColors.toHex(StatusColors.palette.first);
  late bool _countsTowardsValue =
      _initial['countsTowardsValue'] as bool? ?? false;
  late bool _isActive = _initial['isActive'] as bool? ?? true;

  bool _has(ReferenceField field) => widget.definition.fields.contains(field);

  @override
  void dispose() {
    _name.dispose();
    _postalCode.dispose();
    _description.dispose();
    super.dispose();
  }

  Map<String, Object?> _body() => {
    'name': _name.text,
    if (_has(ReferenceField.postalCode)) 'postalCode': _postalCode.text,
    if (_has(ReferenceField.description))
      'description': _description.text.trim().isEmpty
          ? null
          : _description.text,
    if (_has(ReferenceField.color)) 'color': _color,
    if (_has(ReferenceField.countsTowardsValue))
      'countsTowardsValue': _countsTowardsValue,
    'isActive': _isActive,
  };

  Future<void> _submit() async {
    final definition = widget.definition;
    final record = widget.record;
    final api = ref.read(referenceApiProvider);
    late T saved;
    final ok = await submit(() async {
      saved = record == null
          ? await api.insert(definition.resource, _body(), definition.fromJson)
          : await api.update(
              definition.resource,
              record.id,
              _body(),
              definition.fromJson,
            );
    });
    if (ok && mounted) Navigator.of(context).pop(saved);
  }

  @override
  Widget build(BuildContext context) {
    final definition = widget.definition;
    final record = widget.record;
    final countsLock = record == null
        ? null
        : definition.countsTowardsValueLock?.call(record);
    const gap = SizedBox(height: AppSpacing.lg);

    return EntityFormDialog(
      title: record == null ? definition.newLabel : 'Uredi: ${record.name}',
      child: Form(
        key: formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SrTextField(
              label: 'Naziv',
              helper: 'Najviše 100 znakova.',
              controller: _name,
              validator: Validators.referenceName,
              forceErrorText: serverError('name'),
              onChanged: clearServerError,
              textInputAction: TextInputAction.next,
            ),
            if (_has(ReferenceField.postalCode)) ...[
              gap,
              SrTextField(
                label: 'Poštanski broj',
                hint: '88000',
                helper: 'Tačno 5 cifara, npr. 88000.',
                controller: _postalCode,
                validator: Validators.postalCode,
                forceErrorText: serverError('postalCode'),
                onChanged: clearServerError,
                textInputAction: TextInputAction.next,
              ),
            ],
            if (_has(ReferenceField.description)) ...[
              gap,
              SrTextField(
                label: 'Opis',
                helper: 'Nije obavezan. Najviše 500 znakova.',
                controller: _description,
                validator: Validators.description,
                forceErrorText: serverError('description'),
                onChanged: clearServerError,
                textInputAction: TextInputAction.next,
              ),
            ],
            if (_has(ReferenceField.color)) ...[
              gap,
              _ColorPicker(
                selected: _color,
                errorText: serverError('color'),
                onSelected: (color) {
                  clearServerError();
                  setState(() => _color = color);
                },
              ),
            ],
            if (_has(ReferenceField.countsTowardsValue)) ...[
              gap,
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Uračunava se u vrijednost'),
                subtitle: countsLock == null ? null : Text(countsLock),
                value: _countsTowardsValue,
                onChanged: countsLock == null
                    ? (value) => setState(() => _countsTowardsValue = value)
                    : null,
              ),
            ],
            // Postojećem zapisu status mijenja samo akcija u tabeli, koja traži potvrdu (upute §6).
            if (record == null) ...[
              gap,
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Aktivan'),
                value: _isActive,
                onChanged: (value) => setState(() => _isActive = value),
              ),
            ],
            FormErrorText(apiError?.message),
            gap,
            SubmitButton(label: 'Sačuvaj', busy: busy, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}

/// Izbor boje statusa iz prigušene palete. Boja zapisa koja nije u paleti ostaje ponuđena.
class _ColorPicker extends StatelessWidget {
  const _ColorPicker({
    required this.selected,
    required this.onSelected,
    this.errorText,
  });

  final String selected;
  final ValueChanged<String> onSelected;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    final options = [
      for (final color in StatusColors.palette) StatusColors.toHex(color),
    ];
    if (!options.contains(selected)) options.add(selected);
    final error = errorText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('Boja'),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final hex in options)
              Tooltip(
                message: hex,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  // Pune boje umjesto providnog Material sloja.
                  hoverColor: colors.background,
                  highlightColor: colors.background,
                  splashColor: colors.background,
                  onTap: () => onSelected(hex),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: StatusColors.fromHex(hex),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: hex == selected
                            ? colors.textPrimary
                            : colors.border,
                        width: AppSpacing.xs / 2,
                      ),
                    ),
                    child: SizedBox.square(
                      dimension: AppSpacing.xxl,
                      child: hex == selected
                          ? Icon(Icons.check, color: colors.onPrimary)
                          : null,
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (error != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            error,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: colors.danger),
          ),
        ],
      ],
    );
  }
}
