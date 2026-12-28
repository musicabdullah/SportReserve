import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

/// Okrugla slika profila; bez slike (ili kad se ne može prikazati) stoje inicijali.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, required this.user, required this.image});

  static const double size = 96;

  final UserProfile user;
  final Uint8List? image;

  @override
  Widget build(BuildContext context) {
    final image = this.image;
    final initials = _Initials(user);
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
}

class _Initials extends StatelessWidget {
  const _Initials(this.user);

  final UserProfile user;

  @override
  Widget build(BuildContext context) {
    final colors = context.srColors;
    final initials = [
      user.firstName,
      user.lastName,
    ].map((name) => name.trim().characters.take(1).toUpperCase()).join();
    return ColoredBox(
      color: colors.primary,
      child: Center(
        child: Text(
          initials,
          style: Theme.of(context).textTheme.headlineMedium
              ?.copyWith(color: colors.onPrimary, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
