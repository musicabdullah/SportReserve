/// Stanje termina kako ga računa backend (`SlotStatus`).
enum SlotStatus {
  free('slobodan'),
  booked('zauzet'),
  blocked('blokiran');

  const SlotStatus(this.label);

  final String label;

  static SlotStatus fromJson(String value) => switch (value) {
    'Free' => free,
    'Booked' => booked,
    'Blocked' => blocked,
    _ => throw FormatException('Nepoznato stanje termina: $value'),
  };
}

/// Termin terena (`SlotResponse`). Vrijeme je u UTC; prikaz ide kroz `DateFormatter`.
class CourtSlot {
  const CourtSlot({
    required this.startUtc,
    required this.endUtc,
    required this.status,
    required this.price,
  });

  factory CourtSlot.fromJson(Map<String, dynamic> json) => CourtSlot(
    startUtc: DateTime.parse(json['startUtc'] as String),
    endUtc: DateTime.parse(json['endUtc'] as String),
    status: SlotStatus.fromJson(json['status'] as String),
    price: json['price'] as num,
  );

  final DateTime startUtc;
  final DateTime endUtc;
  final SlotStatus status;
  final num price;
}
