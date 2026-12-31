import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../../widgets/entity_form_dialog.dart';
import '../../../widgets/reference_dropdown.dart';
import '../../reference_data/data/reference_api.dart';
import '../../reference_data/presentation/reference_definitions.dart';
import '../data/court.dart';

/// Opcije padajućih lista forme terena, učitane prije otvaranja forme (preduslov, upute §6).
class CourtFormOptions {
  const CourtFormOptions({
    required this.sports,
    required this.surfaceTypes,
    required this.courtTypes,
    this.facilities = const [],
  });

  final List<LookupOption> sports;
  final List<LookupOption> surfaceTypes;
  final List<LookupOption> courtTypes;

  /// Aktivni objekti; samo za novi teren bez unaprijed zadanog objekta (ekran Tereni).
  final List<LookupOption> facilities;
}

/// Forma za novi teren ili izmjenu postojećeg ([court]). Na uspjeh se zatvara i vraća sačuvani teren.
///
/// Novi teren pripada objektu [facility] (panel objekta) ili objektu izabranom u formi (ekran Tereni).
/// Izmjena ne mijenja objekat: `CourtUpdateRequest` ga nema, jer bi s terenom prešle i rezervacije.
class CourtFormDialog extends ConsumerStatefulWidget {
  const CourtFormDialog({
    super.key,
    required this.options,
    this.court,
    this.facility,
  });

  final CourtFormOptions options;
  final Court? court;
  final LookupOption? facility;

  @override
  ConsumerState<CourtFormDialog> createState() => _CourtFormDialogState();
}

class _CourtFormDialogState extends ConsumerState<CourtFormDialog>
    with ApiFormState<CourtFormDialog> {
  static const int _defaultDuration = 60;

  late final Court? _court = widget.court;

  // Objekat je zadan kod izmjene i u panelu objekta; tada se samo prikazuje.
  late final String? _fixedFacilityName =
      _court?.sportsFacilityName ?? widget.facility?.name;
  late final _facilityName = TextEditingController(text: _fixedFacilityName);
  late final _name = TextEditingController(text: _court?.name);
  late final _capacity = TextEditingController(
    text: _court == null ? null : '${_court.capacity}',
  );
  late final _price = TextEditingController(
    text: _court?.price.toStringAsFixed(2).replaceAll('.', ','),
  );

  late List<LookupOption> _sports = widget.options.sports;
  late List<LookupOption> _surfaceTypes = widget.options.surfaceTypes;
  late List<LookupOption> _courtTypes = widget.options.courtTypes;

  late int? _facilityId = widget.facility?.id;
  late int? _sportId = _court?.sportId;
  late int? _surfaceTypeId = _court?.surfaceTypeId;
  late int? _courtTypeId = _court?.courtTypeId;
  late int _duration = _court?.slotDurationMinutes ?? _defaultDuration;
  bool _isActive = true;

  @override
  void dispose() {
    _facilityName.dispose();
    _name.dispose();
    _capacity.dispose();
    _price.dispose();
    super.dispose();
  }

  Map<String, Object?> _body() => {
    'name': _name.text,
    'sportId': _sportId,
    'surfaceTypeId': _surfaceTypeId,
    'courtTypeId': _courtTypeId,
    'capacity': int.parse(_capacity.text.trim()),
    'slotDurationMinutes': _duration,
    'price': Validators.parsePrice(_price.text),
    // Izmjena zadržava postojeći status; mijenja ga samo akcija u tabeli s potvrdom.
    'isActive': _court?.isActive ?? _isActive,
  };

  Future<void> _submit() async {
    final court = _court;
    final api = ref.read(referenceApiProvider);
    late Court saved;
    final ok = await submit(() async {
      saved = court == null
          ? await api.insert('courts', {
              ..._body(),
              'sportsFacilityId': _facilityId,
            }, Court.fromJson)
          : await api.update('courts', court.id, _body(), Court.fromJson);
    });
    if (ok && mounted) Navigator.of(context).pop(saved);
  }

  /// Objekat: kod izmjene i u panelu objekta samo prikaz, na ekranu Tereni izbor aktivnog objekta.
  Widget _facilityField() {
    if (_fixedFacilityName != null) {
      return SrTextField(
        label: 'Objekat',
        controller: _facilityName,
        helper: _court == null
            ? null
            : 'Teren se ne premješta u drugi objekat.',
        enabled: false,
      );
    }
    return SrDropdownField<int>(
      label: 'Objekat',
      initialValue: _facilityId,
      items: [
        for (final option in widget.options.facilities)
          DropdownMenuItem(value: option.id, child: Text(option.name)),
      ],
      onChanged: (id) {
        clearServerError();
        setState(() => _facilityId = id);
      },
      validator: (id) => id == null ? 'Objekat je obavezan.' : null,
      errorText: serverError('sportsFacilityId'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final court = _court;
    const gap = SizedBox(height: AppSpacing.lg);

    return EntityFormDialog(
      title: court == null ? 'Novi teren' : 'Uredi: ${court.name}',
      child: Form(
        key: formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _facilityField(),
            gap,
            SrTextField(
              label: 'Naziv',
              hint: 'Teren A',
              helper: 'Najviše 100 znakova.',
              controller: _name,
              validator: Validators.referenceName,
              forceErrorText: serverError('name'),
              onChanged: clearServerError,
              textInputAction: TextInputAction.next,
            ),
            gap,
            ReferenceDropdown(
              label: 'Sport',
              options: _sports,
              value: _sportId,
              onChanged: (id) {
                clearServerError();
                setState(() => _sportId = id);
              },
              requiredMessage: 'Sport je obavezan.',
              definition: sportsDefinition,
              onAdded: (sport) => setState(() {
                _sports = [..._sports, sport];
                _sportId = sport.id;
              }),
              errorText: serverError('sportId'),
            ),
            gap,
            ReferenceDropdown(
              label: 'Vrsta podloge',
              options: _surfaceTypes,
              value: _surfaceTypeId,
              onChanged: (id) {
                clearServerError();
                setState(() => _surfaceTypeId = id);
              },
              requiredMessage: 'Vrsta podloge je obavezna.',
              definition: surfaceTypesDefinition,
              onAdded: (surface) => setState(() {
                _surfaceTypes = [..._surfaceTypes, surface];
                _surfaceTypeId = surface.id;
              }),
              errorText: serverError('surfaceTypeId'),
            ),
            gap,
            ReferenceDropdown(
              label: 'Tip terena',
              options: _courtTypes,
              value: _courtTypeId,
              onChanged: (id) {
                clearServerError();
                setState(() => _courtTypeId = id);
              },
              requiredMessage: 'Tip terena je obavezan.',
              definition: courtTypesDefinition,
              onAdded: (type) => setState(() {
                _courtTypes = [..._courtTypes, type];
                _courtTypeId = type.id;
              }),
              errorText: serverError('courtTypeId'),
            ),
            gap,
            SrTextField(
              label: 'Kapacitet (broj igrača)',
              hint: '10',
              helper: 'Cijeli broj od 1 do 500.',
              controller: _capacity,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              validator: Validators.capacity,
              forceErrorText: serverError('capacity'),
              onChanged: clearServerError,
              textInputAction: TextInputAction.next,
            ),
            gap,
            SrDropdownField<int>(
              label: 'Trajanje termina',
              initialValue: _duration,
              items: [
                for (final minutes in Court.slotDurations)
                  DropdownMenuItem(value: minutes, child: Text('$minutes min')),
              ],
              onChanged: (minutes) {
                if (minutes == null) return;
                clearServerError();
                setState(() => _duration = minutes);
              },
              errorText: serverError('slotDurationMinutes'),
            ),
            gap,
            SrTextField(
              label: 'Cijena termina (KM)',
              hint: '60,00',
              helper:
                  'Od 0,00 do 1.000,00 KM, najviše 2 decimale. Nova cijena važi '
                  'samo za nove rezervacije.',
              controller: _price,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              validator: Validators.price,
              forceErrorText: serverError('price'),
              onChanged: clearServerError,
            ),
            // Postojećem terenu status mijenja samo akcija u tabeli, koja traži potvrdu (upute §6).
            if (court == null) ...[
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
