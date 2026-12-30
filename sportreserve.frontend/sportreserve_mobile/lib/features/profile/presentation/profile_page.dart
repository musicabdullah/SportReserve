import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../../route_paths.dart';
import '../../reservations/data/my_reservations_changes.dart';
import '../data/profile_api.dart';

/// Profil prijavljenog korisnika: slika, podaci, ulaz u izmjene i historiju, odjava.
class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({super.key});

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  // Slika na ekranu je mala, pa se prije slanja smanji.
  static const double _maxImageSide = 800;
  static const int _imageQuality = 85;

  Uint8List? _image;
  bool _uploading = false;
  String? _imageError;

  @override
  void initState() {
    super.initState();
    // Rezervacija je mogla nastati prije nego što je tab prvi put otvoren, pa se profil čita ponovo.
    _refresh();
  }

  /// Profil ide prvi: on kaže ima li korisnik sliku. Kad ne uspije, slika se ne traži, pa je i poruka jedna.
  Future<void> _refresh() async {
    if (await _loadProfile() && mounted) await _loadImage();
  }

  Future<bool> _loadProfile() async {
    try {
      final user = await ref.read(profileApiProvider).getProfile();
      if (mounted) ref.read(authControllerProvider.notifier).updateUser(user);
      return true;
    } on ApiException catch (e) {
      _showMessage(e.message);
      return false;
    }
  }

  Future<void> _loadImage() async {
    final hasImage = ref.read(authControllerProvider).value?.user.hasImage;
    if (hasImage != true) return;
    final shown = _image;
    try {
      final image = await ref.read(profileApiProvider).getImage();
      // Slika izabrana u međuvremenu je novija od pročitane.
      if (mounted && identical(_image, shown)) setState(() => _image = image);
    } on ApiException catch (e) {
      _showMessage(e.message);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _changeImage() async {
    setState(() {
      _uploading = true;
      _imageError = null;
    });
    String? error;
    try {
      error = await _pickAndUpload();
    } on PlatformException {
      error = 'Slika se ne može otvoriti. Izaberite drugu sliku.';
    } on ApiException catch (e) {
      error = e.fieldError('image') ?? e.message;
    }
    if (!mounted) return;
    setState(() {
      _uploading = false;
      _imageError = error;
    });
  }

  /// Vraća poruku greške, ili `null` kad je slika poslana ili je korisnik odustao.
  Future<String?> _pickAndUpload() async {
    final api = ref.read(profileApiProvider);
    final picked = await ref
        .read(imagePickerProvider)
        .pickImage(
          source: ImageSource.gallery,
          maxWidth: _maxImageSide,
          maxHeight: _maxImageSide,
          imageQuality: _imageQuality,
        );
    if (picked == null) return null;

    final bytes = await picked.readAsBytes();
    if (bytes.length > ProfileApi.maxImageBytes) {
      return 'Slika može imati najviše 2 MB.';
    }
    await api.uploadImage(bytes);
    if (!mounted) return null;
    setState(() => _image = bytes);
    _showMessage('Slika profila je promijenjena.');
    await _loadProfile();
    return null;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(myReservationsChangesProvider, (_, change) {
      // Broj rezervacija; pri odjavi se stanje vraća na 0, a tada nema šta učitati.
      if (change.version > 0) _loadProfile();
    });
    final user = ref.watch(authControllerProvider).value?.user;

    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: user == null
          ? const SizedBox.shrink()
          : RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  _buildHeader(user),
                  const SizedBox(height: AppSpacing.lg),
                  _InfoCard(user),
                  const SizedBox(height: AppSpacing.lg),
                  const _ActionsCard(),
                  const SizedBox(height: AppSpacing.xl),
                  OutlinedButton.icon(
                    onPressed: () =>
                        ref.read(authControllerProvider.notifier).logout(),
                    icon: const Icon(Icons.logout),
                    label: const Text('Odjava'),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildHeader(UserProfile user) {
    return Column(
      children: [
        ProfileAvatar(
          firstName: user.firstName,
          lastName: user.lastName,
          image: _image,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          user.fullName,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: context.srColors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton.icon(
          onPressed: _uploading ? null : _changeImage,
          icon: const Icon(Icons.photo_library_outlined),
          label: Text(_uploading ? 'Slanje slike…' : 'Promijeni sliku'),
        ),
        FormErrorText(_imageError),
      ],
    );
  }
}

/// Podaci u dvije kolone: naziv s ikonicom lijevo, vrijednost desno.
class _InfoCard extends StatelessWidget {
  const _InfoCard(this.user);

  final UserProfile user;

  @override
  Widget build(BuildContext context) {
    final rows = [
      (Icons.person_outline, 'Korisničko ime', user.username),
      (Icons.email_outlined, 'Email', user.email),
      (Icons.phone_outlined, 'Telefon', user.phone),
      (Icons.location_city_outlined, 'Grad', user.cityName ?? 'Nije unesen'),
      (
        Icons.calendar_today_outlined,
        'Datum registracije',
        DateFormatter.date(user.registeredAt),
      ),
      (Icons.event_note, 'Broj rezervacija', '${user.reservationCount}'),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          children: [
            for (final (index, (icon, label, value)) in rows.indexed) ...[
              if (index > 0) const Divider(height: AppSpacing.xl),
              _InfoRow(icon, label, value),
            ],
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.icon, this.label, this.value);

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    final style = Theme.of(context).textTheme.bodyLarge;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: colors.textSecondary),
        const SizedBox(width: AppSpacing.md),
        Text(label, style: style?.copyWith(color: colors.textSecondary)),
        const SizedBox(width: AppSpacing.lg),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: style?.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _ActionsCard extends StatelessWidget {
  const _ActionsCard();

  @override
  Widget build(BuildContext context) {
    const actions = [
      (Icons.edit_outlined, 'Izmijeni podatke', editProfilePath),
      (Icons.lock_outline, 'Promijeni lozinku', changePasswordPath),
      (Icons.history, 'Historija aktivnosti', activityPath),
    ];
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final (index, (icon, label, path)) in actions.indexed) ...[
            if (index > 0) const Divider(height: 1),
            ListTile(
              leading: Icon(icon),
              title: Text(label),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push(path),
            ),
          ],
        ],
      ),
    );
  }
}
