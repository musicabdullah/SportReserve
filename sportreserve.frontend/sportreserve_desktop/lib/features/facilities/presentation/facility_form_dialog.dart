import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../../widgets/entity_form_dialog.dart';
import '../../../widgets/reference_dropdown.dart';
import '../../reference_data/data/reference_api.dart';
import '../../reference_data/presentation/reference_definitions.dart';
import '../data/facility.dart';

/// Forma za novi objekat ili izmjenu postojećeg ([facility]). Na uspjeh se zatvara i vraća sačuvani objekat.
///
/// [cities] su aktivni gradovi (uz trenutni grad objekta kod izmjene), učitani prije otvaranja forme.
/// [initialCityId] je grad upravo dodan iz modala kad aktivnih gradova nije bilo.
class FacilityFormDialog extends ConsumerStatefulWidget {
  const FacilityFormDialog({
    super.key,
    required this.cities,
    this.facility,
    this.initialCityId,
  });

  final List<LookupOption> cities;
  final Facility? facility;
  final int? initialCityId;

  @override
  ConsumerState<FacilityFormDialog> createState() => _FacilityFormDialogState();
}

class _FacilityFormDialogState extends ConsumerState<FacilityFormDialog>
    with ApiFormState<FacilityFormDialog> {
  late final Facility? _facility = widget.facility;

  late final _name = TextEditingController(text: _facility?.name);
  late final _address = TextEditingController(text: _facility?.address);
  late final _phone = TextEditingController(text: _facility?.phone);
  late final _workingHours = TextEditingController(
    text: _facility?.workingHours,
  );
  late final _description = TextEditingController(text: _facility?.description);

  late List<LookupOption> _cities = widget.cities;
  late int? _cityId = _facility?.cityId ?? widget.initialCityId;
  bool _isActive = true;

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _phone.dispose();
    _workingHours.dispose();
    _description.dispose();
    super.dispose();
  }

  Map<String, Object?> _body() => {
    'name': _name.text,
    'address': _address.text,
    'description': _description.text.trim().isEmpty ? null : _description.text,
    'phone': _phone.text,
    'workingHours': _workingHours.text,
    'cityId': _cityId,
    // Izmjena zadržava postojeći status; mijenja ga samo akcija u tabeli s potvrdom.
    'isActive': _facility?.isActive ?? _isActive,
  };

  Future<void> _submit() async {
    final facility = _facility;
    final api = ref.read(referenceApiProvider);
    late Facility saved;
    final ok = await submit(() async {
      saved = facility == null
          ? await api.insert('facilities', _body(), Facility.fromJson)
          : await api.update(
              'facilities',
              facility.id,
              _body(),
              Facility.fromJson,
            );
    });
    if (ok && mounted) Navigator.of(context).pop(saved);
  }

  @override
  Widget build(BuildContext context) {
    final facility = _facility;
    const gap = SizedBox(height: AppSpacing.lg);

    return EntityFormDialog(
      title: facility == null ? 'Novi objekat' : 'Uredi: ${facility.name}',
      child: Form(
        key: formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SrTextField(
              label: 'Naziv',
              hint: 'SC Neretva',
              helper: 'Najviše 150 znakova.',
              controller: _name,
              validator: Validators.facilityName,
              forceErrorText: serverError('name'),
              onChanged: clearServerError,
              textInputAction: TextInputAction.next,
            ),
            gap,
            ReferenceDropdown(
              label: 'Grad',
              options: _cities,
              value: _cityId,
              onChanged: (id) {
                clearServerError();
                setState(() => _cityId = id);
              },
              requiredMessage: 'Grad je obavezan.',
              definition: citiesDefinition,
              onAdded: (city) => setState(() {
                _cities = [..._cities, city];
                _cityId = city.id;
              }),
              errorText: serverError('cityId'),
            ),
            gap,
            SrTextField(
              label: 'Adresa',
              hint: 'Bulevar 12',
              helper: 'Najviše 200 znakova.',
              controller: _address,
              validator: Validators.address,
              forceErrorText: serverError('address'),
              onChanged: clearServerError,
              textInputAction: TextInputAction.next,
            ),
            gap,
            SrTextField(
              label: 'Telefon',
              hint: '036 123 456',
              helper: '8 do 15 cifara, razmaci i + su dozvoljeni.',
              controller: _phone,
              keyboardType: TextInputType.phone,
              validator: Validators.phone,
              forceErrorText: serverError('phone'),
              onChanged: clearServerError,
              textInputAction: TextInputAction.next,
            ),
            gap,
            SrTextField(
              label: 'Radno vrijeme',
              hint: 'Pon–Pet 08–22, Sub–Ned 09–20',
              helper: 'Informativno za korisnike; termine određuje raspored terena.',
              controller: _workingHours,
              validator: Validators.workingHours,
              forceErrorText: serverError('workingHours'),
              onChanged: clearServerError,
              textInputAction: TextInputAction.next,
            ),
            gap,
            SrTextField(
              label: 'Opis',
              helper: 'Nije obavezan. Najviše 1000 znakova.',
              controller: _description,
              validator: Validators.facilityDescription,
              forceErrorText: serverError('description'),
              onChanged: clearServerError,
            ),
            // Postojećem objektu status mijenja samo akcija u tabeli, koja traži potvrdu (upute §6).
            if (facility == null) ...[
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
