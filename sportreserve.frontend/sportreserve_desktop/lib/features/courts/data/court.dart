/// Teren za administraciju. Polja su ista kao `CourtResponse` na backendu.
class Court {
  const Court({
    required this.id,
    required this.name,
    required this.sportsFacilityId,
    required this.sportsFacilityName,
    required this.sportId,
    required this.sportName,
    required this.surfaceTypeId,
    required this.surfaceTypeName,
    required this.courtTypeId,
    required this.courtTypeName,
    required this.capacity,
    required this.slotDurationMinutes,
    required this.price,
    required this.isActive,
  });

  factory Court.fromJson(Map<String, dynamic> json) => Court(
    id: json['id'] as int,
    name: json['name'] as String,
    sportsFacilityId: json['sportsFacilityId'] as int,
    sportsFacilityName: json['sportsFacilityName'] as String,
    sportId: json['sportId'] as int,
    sportName: json['sportName'] as String,
    surfaceTypeId: json['surfaceTypeId'] as int,
    surfaceTypeName: json['surfaceTypeName'] as String,
    courtTypeId: json['courtTypeId'] as int,
    courtTypeName: json['courtTypeName'] as String,
    capacity: json['capacity'] as int,
    slotDurationMinutes: json['slotDurationMinutes'] as int,
    price: json['price'] as num,
    isActive: json['isActive'] as bool,
  );

  /// Trajanja termina koja backend prihvata (`CourtUpdateRequest.SlotDurationMinutes`).
  static const List<int> slotDurations = [30, 60, 90];

  final int id;
  final String name;
  final int sportsFacilityId;
  final String sportsFacilityName;
  final int sportId;
  final String sportName;
  final int surfaceTypeId;
  final String surfaceTypeName;
  final int courtTypeId;
  final String courtTypeName;
  final int capacity;
  final int slotDurationMinutes;
  final num price;
  final bool isActive;

  /// Tijelo `CourtUpdateRequest`: bez objekta, jer se teren ne premješta u drugi objekat.
  Map<String, Object?> toRequestJson() => {
    'name': name,
    'sportId': sportId,
    'surfaceTypeId': surfaceTypeId,
    'courtTypeId': courtTypeId,
    'capacity': capacity,
    'slotDurationMinutes': slotDurationMinutes,
    'price': price,
    'isActive': isActive,
  };
}
