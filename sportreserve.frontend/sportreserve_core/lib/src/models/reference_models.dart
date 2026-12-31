/// Zapis šifarnika. Polja su ista kao u backend DTO-ima (`SportReserve.Model/Responses`).
abstract class ReferenceRecord {
  const ReferenceRecord({
    required this.id,
    required this.name,
    required this.isActive,
  });

  final int id;
  final String name;
  final bool isActive;

  /// Sistemski zapis štiti backend: ne briše se i ne deaktivira.
  bool get isSystem => false;

  /// Tijelo zahtjeva za izmjenu. Šalje samo polja requesta, nikad `id`, `code` ni `isSystem`.
  Map<String, Object?> toRequestJson();
}

/// Šifarnik koji ima samo naziv i status (`ReferenceResponse`).
class ReferenceItem extends ReferenceRecord {
  const ReferenceItem({
    required super.id,
    required super.name,
    required super.isActive,
  });

  factory ReferenceItem.fromJson(Map<String, dynamic> json) => ReferenceItem(
    id: json['id'] as int,
    name: json['name'] as String,
    isActive: json['isActive'] as bool,
  );

  @override
  Map<String, Object?> toRequestJson() => {'name': name, 'isActive': isActive};
}

class City extends ReferenceRecord {
  const City({
    required super.id,
    required super.name,
    required this.postalCode,
    required super.isActive,
  });

  factory City.fromJson(Map<String, dynamic> json) => City(
    id: json['id'] as int,
    name: json['name'] as String,
    postalCode: json['postalCode'] as String,
    isActive: json['isActive'] as bool,
  );

  final String postalCode;

  @override
  Map<String, Object?> toRequestJson() => {
    'name': name,
    'postalCode': postalCode,
    'isActive': isActive,
  };
}

class Sport extends ReferenceRecord {
  const Sport({
    required super.id,
    required super.name,
    required this.description,
    required super.isActive,
  });

  factory Sport.fromJson(Map<String, dynamic> json) => Sport(
    id: json['id'] as int,
    name: json['name'] as String,
    description: json['description'] as String?,
    isActive: json['isActive'] as bool,
  );

  final String? description;

  @override
  Map<String, Object?> toRequestJson() => {
    'name': name,
    'description': description,
    'isActive': isActive,
  };
}

class ReservationStatus extends ReferenceRecord {
  const ReservationStatus({
    required super.id,
    required super.name,
    required this.code,
    required this.description,
    required this.color,
    required this.countsTowardsValue,
    required this.isSystem,
    required super.isActive,
  });

  factory ReservationStatus.fromJson(Map<String, dynamic> json) =>
      ReservationStatus(
        id: json['id'] as int,
        name: json['name'] as String,
        code: json['code'] as String?,
        description: json['description'] as String?,
        color: json['color'] as String,
        countsTowardsValue: json['countsTowardsValue'] as bool,
        isSystem: json['isSystem'] as bool,
        isActive: json['isActive'] as bool,
      );

  // Odgovaraju backend `ReservationStatusCodes`.
  static const String pendingCode = 'Pending';
  static const String confirmedCode = 'Confirmed';
  static const String completedCode = 'Completed';
  static const String cancelledCode = 'Cancelled';

  /// Kod sistemskog statusa; `null` za status koji je dodao administrator.
  final String? code;
  final String? description;

  /// Boja u obliku `#RRGGBB`.
  final String color;
  final bool countsTowardsValue;

  @override
  final bool isSystem;

  bool get isCancelled => code == cancelledCode;

  @override
  Map<String, Object?> toRequestJson() => {
    'name': name,
    'description': description,
    'color': color,
    'countsTowardsValue': countsTowardsValue,
    'isActive': isActive,
  };
}

class Role extends ReferenceRecord {
  const Role({
    required super.id,
    required super.name,
    required this.isSystem,
    required super.isActive,
  });

  factory Role.fromJson(Map<String, dynamic> json) => Role(
    id: json['id'] as int,
    name: json['name'] as String,
    isSystem: json['isSystem'] as bool,
    isActive: json['isActive'] as bool,
  );

  @override
  final bool isSystem;

  @override
  Map<String, Object?> toRequestJson() => {'name': name, 'isActive': isActive};
}
