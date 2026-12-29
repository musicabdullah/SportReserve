import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../reservations/data/my_reservations_changes.dart';
import 'facility_api.dart';
import 'public_facility.dart';

/// Preporučen objekat i razlozi preporuke (`RecommendationResponse` na backendu).
class Recommendation {
  const Recommendation({required this.facility, required this.reasons});

  factory Recommendation.fromJson(Map<String, dynamic> json) => Recommendation(
    facility: PublicFacility.fromJson(json['facility'] as Map<String, dynamic>),
    reasons: [for (final reason in json['reasons'] as List) reason as String],
  );

  final PublicFacility facility;
  final List<String> reasons;
}

/// Preporuke se same osvježe kad korisnik rezerviše, otkaže ili promijeni grad u profilu.
final recommendationsProvider =
    FutureProvider.autoDispose<List<Recommendation>>((ref) {
      ref.watch(myReservationsChangesProvider);
      ref.watch(
        authControllerProvider.select((auth) => auth.value?.user.cityId),
      );
      return ref.watch(facilityApiProvider).getRecommendations();
    }, retry: (retryCount, error) => null);
