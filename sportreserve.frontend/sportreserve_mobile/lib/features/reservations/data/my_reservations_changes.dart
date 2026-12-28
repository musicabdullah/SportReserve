import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Javlja listi "Moje rezervacije" da je korisnik napravio ili otkazao rezervaciju.
///
/// Tab ostaje živ dok su otvoreni drugi ekrani, pa se sam ne bi ponovo učitao. `version` raste pri
/// svakoj promjeni, jer se dva jednaka stanja ne bi javila slušaocu.
class MyReservationsChanges extends Notifier<({int version, int? createdId})> {
  @override
  ({int version, int? createdId}) build() => (version: 0, createdId: null);

  /// [createdId] je nova rezervacija, koju lista stavlja na vrh.
  void notify({int? createdId}) =>
      state = (version: state.version + 1, createdId: createdId);
}

final myReservationsChangesProvider =
    NotifierProvider<MyReservationsChanges, ({int version, int? createdId})>(
      MyReservationsChanges.new,
    );
