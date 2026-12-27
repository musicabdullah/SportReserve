/// Objekat na početnom ekranu. Polja su ista kao `PublicFacilityResponse` na backendu.
///
/// Sportovi, broj terena i najniža cijena su izvedeni iz aktivnih terena.
class PublicFacility {
  const PublicFacility({
    required this.id,
    required this.name,
    required this.cityName,
    required this.address,
    required this.sports,
    required this.courtCount,
    required this.minPrice,
  });

  factory PublicFacility.fromJson(Map<String, dynamic> json) => PublicFacility(
    id: json['id'] as int,
    name: json['name'] as String,
    cityName: json['cityName'] as String,
    address: json['address'] as String,
    sports: [for (final sport in json['sports'] as List) sport as String],
    courtCount: json['courtCount'] as int,
    minPrice: json['minPrice'] as num,
  );

  final int id;
  final String name;
  final String cityName;
  final String address;
  final List<String> sports;
  final int courtCount;
  final num minPrice;
}

/// Detalji objekta s aktivnim terenima (`PublicFacilityDetailsResponse`).
class PublicFacilityDetails {
  const PublicFacilityDetails({
    required this.id,
    required this.name,
    required this.cityName,
    required this.address,
    required this.description,
    required this.phone,
    required this.workingHours,
    required this.courts,
  });

  factory PublicFacilityDetails.fromJson(Map<String, dynamic> json) =>
      PublicFacilityDetails(
        id: json['id'] as int,
        name: json['name'] as String,
        cityName: json['cityName'] as String,
        address: json['address'] as String,
        description: json['description'] as String?,
        phone: json['phone'] as String,
        workingHours: json['workingHours'] as String,
        courts: [
          for (final court in json['courts'] as List)
            PublicCourt.fromJson(court as Map<String, dynamic>),
        ],
      );

  final int id;
  final String name;
  final String cityName;
  final String address;
  final String? description;
  final String phone;
  final String workingHours;
  final List<PublicCourt> courts;

  /// Svaki sport jednom, po abecedi, kao na početnom ekranu.
  List<String> get sports =>
      {for (final court in courts) court.sportName}.toList()..sort();
}

/// Aktivan teren objekta (`PublicCourtResponse`).
class PublicCourt {
  const PublicCourt({
    required this.id,
    required this.name,
    required this.sportName,
    required this.surfaceTypeName,
    required this.capacity,
    required this.slotDurationMinutes,
    required this.price,
  });

  factory PublicCourt.fromJson(Map<String, dynamic> json) => PublicCourt(
    id: json['id'] as int,
    name: json['name'] as String,
    sportName: json['sportName'] as String,
    surfaceTypeName: json['surfaceTypeName'] as String,
    capacity: json['capacity'] as int,
    slotDurationMinutes: json['slotDurationMinutes'] as int,
    price: json['price'] as num,
  );

  final int id;
  final String name;
  final String sportName;
  final String surfaceTypeName;
  final int capacity;
  final int slotDurationMinutes;
  final num price;
}
