/// Sportski objekat za administraciju. Polja su ista kao `FacilityResponse` na backendu.
///
/// Sportovi i broj terena su izvedeni iz svih terena objekta.
class Facility {
  const Facility({
    required this.id,
    required this.name,
    required this.cityId,
    required this.cityName,
    required this.address,
    required this.description,
    required this.phone,
    required this.workingHours,
    required this.isActive,
    required this.sports,
    required this.courtCount,
  });

  factory Facility.fromJson(Map<String, dynamic> json) => Facility(
    id: json['id'] as int,
    name: json['name'] as String,
    cityId: json['cityId'] as int,
    cityName: json['cityName'] as String,
    address: json['address'] as String,
    description: json['description'] as String?,
    phone: json['phone'] as String,
    workingHours: json['workingHours'] as String,
    isActive: json['isActive'] as bool,
    sports: [for (final sport in json['sports'] as List) sport as String],
    courtCount: json['courtCount'] as int,
  );

  final int id;
  final String name;
  final int cityId;
  final String cityName;
  final String address;
  final String? description;
  final String phone;
  final String workingHours;
  final bool isActive;
  final List<String> sports;
  final int courtCount;

  /// Tijelo `FacilityRequest`: samo polja requesta, bez `id` i izvedenih polja.
  Map<String, Object?> toRequestJson() => {
    'name': name,
    'address': address,
    'description': description,
    'phone': phone,
    'workingHours': workingHours,
    'cityId': cityId,
    'isActive': isActive,
  };
}
