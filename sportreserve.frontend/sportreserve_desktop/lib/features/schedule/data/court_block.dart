import 'package:material_ui/material_ui.dart';

import 'local_time.dart';

/// Blokada terena (`CourtBlockResponse`). Datum i vrijeme su lokalno vrijeme objekta.
class CourtBlock {
  const CourtBlock({
    required this.id,
    required this.courtId,
    required this.courtName,
    required this.sportsFacilityId,
    required this.sportsFacilityName,
    required this.date,
    required this.start,
    required this.end,
    required this.blockReasonId,
    required this.blockReasonName,
    required this.note,
  });

  factory CourtBlock.fromJson(Map<String, dynamic> json) => CourtBlock(
    id: json['id'] as int,
    courtId: json['courtId'] as int,
    courtName: json['courtName'] as String,
    sportsFacilityId: json['sportsFacilityId'] as int,
    sportsFacilityName: json['sportsFacilityName'] as String,
    date: parseDate(json['date'] as String),
    start: parseTime(json['startTime'] as String),
    end: parseTime(json['endTime'] as String),
    blockReasonId: json['blockReasonId'] as int,
    blockReasonName: json['blockReasonName'] as String,
    note: json['note'] as String?,
  );

  final int id;
  final int courtId;
  final String courtName;
  final int sportsFacilityId;
  final String sportsFacilityName;
  final DateTime date;
  final TimeOfDay start;
  final TimeOfDay end;
  final int blockReasonId;
  final String blockReasonName;
  final String? note;

  /// Blokada iz prošlog dana je sigurno počela. Za današnju odlučuje backend, jer zna sat objekta.
  bool startedBefore(DateTime today) => date.isBefore(today);

  /// Tijelo `CourtBlockRequest`; prazna napomena ide kao `null`.
  static Map<String, Object?> requestJson({
    required int courtId,
    required DateTime date,
    required TimeOfDay start,
    required TimeOfDay end,
    required int blockReasonId,
    required String note,
  }) => {
    'courtId': courtId,
    'date': dateJson(date),
    'startTime': timeJson(start),
    'endTime': timeJson(end),
    'blockReasonId': blockReasonId,
    'note': note.trim().isEmpty ? null : note.trim(),
  };
}
