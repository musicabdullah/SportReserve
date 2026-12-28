import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../facilities/data/facility_api.dart';
import '../data/profile_api.dart';

/// Izmjena ličnih podataka. Forma je popunjena, pa se može promijeniti i samo jedno polje.
class EditProfilePage extends ConsumerStatefulWidget {
  const EditProfilePage({super.key});

  @override
  ConsumerState<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends ConsumerState<EditProfilePage>
    with ApiFormState<EditProfilePage> {
  // Ekran se otvara samo prijavljenom korisniku.
  late final UserProfile _user = ref.read(authControllerProvider).value!.user;

  late final _firstName = TextEditingController(text: _user.firstName);
  late final _lastName = TextEditingController(text: _user.lastName);
  late final _phone = TextEditingController(text: _user.phone);
  late final _username = TextEditingController(text: _user.username);
  late final _email = TextEditingController(text: _user.email);
  late int? _cityId = _user.cityId;

  /// `null` dok se gradovi ne učitaju.
  List<City>? _cities;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadCities();
  }

  @override
  void dispose() {
    for (final controller in [
      _firstName,
      _lastName,
      _phone,
      _username,
      _email,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadCities() async {
    setState(() => _loadError = null);
    try {
      final cities = await ref.read(facilityApiProvider).getCities();
      if (mounted) setState(() => _cities = cities);
    } on ApiException catch (e) {
      if (mounted) setState(() => _loadError = e.message);
    }
  }

  Future<void> _submit() async {
    final messenger = ScaffoldMessenger.of(context);
    final auth = ref.read(authControllerProvider.notifier);
    final saved = await submit(
      () async => auth.updateUser(
        await ref
            .read(profileApiProvider)
            .updateProfile(
              firstName: _firstName.text,
              lastName: _lastName.text,
              phone: _phone.text,
              cityId: _cityId,
            ),
      ),
    );
    if (!saved || !mounted) return;
    messenger.showSnackBar(
      const SnackBar(content: Text('Podaci profila su sačuvani.')),
    );
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final cities = _cities;
    final loadError = _loadError;
    return Scaffold(
      appBar: AppBar(title: const Text('Izmjena podataka')),
      body: loadError != null
          ? ErrorState(message: loadError, onRetry: _loadCities)
          : cities == null
          ? const Center(child: CircularProgressIndicator())
          : _buildForm(cities),
    );
  }

  Widget _buildForm(List<City> cities) {
    const gap = SizedBox(height: AppSpacing.lg);
    // Grad koji je kasnije deaktiviran nije u listi, ali ostaje korisnikov dok ga ne promijeni.
    final hasInactiveCity =
        _user.cityId != null && cities.every((city) => city.id != _user.cityId);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Form(
        key: formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SrTextField(
              label: 'Ime',
              controller: _firstName,
              validator: Validators.firstName,
              forceErrorText: serverError('firstName'),
              onChanged: clearServerError,
              textInputAction: TextInputAction.next,
            ),
            gap,
            SrTextField(
              label: 'Prezime',
              controller: _lastName,
              validator: Validators.lastName,
              forceErrorText: serverError('lastName'),
              onChanged: clearServerError,
              textInputAction: TextInputAction.next,
            ),
            gap,
            SrTextField(
              label: 'Telefon',
              hint: '061 123 456',
              helper: '8 do 15 cifara, razmaci i + na početku su dozvoljeni.',
              controller: _phone,
              validator: Validators.phone,
              forceErrorText: serverError('phone'),
              onChanged: clearServerError,
              keyboardType: TextInputType.phone,
            ),
            gap,
            SrDropdownField<int?>(
              label: 'Grad',
              initialValue: _cityId,
              errorText: serverError('cityId'),
              items: [
                const DropdownMenuItem(child: Text('Bez grada')),
                if (hasInactiveCity)
                  DropdownMenuItem(
                    value: _user.cityId,
                    child: Text(_user.cityName ?? ''),
                  ),
                for (final city in cities)
                  DropdownMenuItem(value: city.id, child: Text(city.name)),
              ],
              onChanged: (id) {
                _cityId = id;
                clearServerError();
              },
            ),
            gap,
            SrTextField(
              label: 'Korisničko ime',
              controller: _username,
              enabled: false,
            ),
            gap,
            SrTextField(
              label: 'Email',
              helper:
                  'Korisničko ime i email služe za prijavu i ne mijenjaju se.',
              controller: _email,
              enabled: false,
            ),
            FormErrorText(apiError?.message),
            const SizedBox(height: AppSpacing.xl),
            SubmitButton(label: 'Sačuvaj', busy: busy, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}
