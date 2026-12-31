import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../theme/sr_colors.dart';

/// Okrugla slika profila; bez slike (ili kad se ne može prikazati) stoje inicijali.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.firstName,
    required this.lastName,
    required this.image,
    this.size = 96,
  });

  // Udio visine avatara koji zauzimaju inicijali.
  static const double _initialsScale = 0.3;

  final String firstName;
  final String lastName;
  final Uint8List? image;
  final double size;

  @override
  Widget build(BuildContext context) {
    final image = this.image;
    final initials = _initials(context);
    return ClipOval(
      child: SizedBox.square(
        dimension: size,
        child: image == null
            ? initials
            : Image.memory(
                image,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                semanticLabel: 'Slika profila',
                errorBuilder: (_, _, _) => initials,
              ),
      ),
    );
  }

  Widget _initials(BuildContext context) {
    final colors = context.srColors;
    final initials = [
      firstName,
      lastName,
    ].map((name) => name.trim().characters.take(1).toUpperCase()).join();
    return ColoredBox(
      color: colors.primary,
      child: Center(
        child: Text(
          initials,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
            color: colors.onPrimary,
            fontSize: size * _initialsScale,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
