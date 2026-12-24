import 'package:material_ui/material_ui.dart';

import 'local_time.dart';

/// Interval sedmičnog rasporeda terena (`CourtScheduleResponse`).
///
/// [day] je dan u sedmici kao u Dartu: 1 = ponedjeljak … 7 = nedjelja (`DateTime.monday`).
class CourtSchedule {
  const CourtSchedule({
    required this.id,
    required this.courtId,
    required this.day,
    required this.start,
    required this.end,
  });

  factory CourtSchedule.fromJson(Map<String, dynamic> json) => CourtSchedule(
    id: json['id'] as int,
    courtId: json['courtId'] as int,
    day: dayFromJson(json['dayOfWeek'] as String),
    start: parseTime(json['startTime'] as String),
    end: parseTime(json['endTime'] as String),
  );

  // Backend šalje `DayOfWeek` kao engleski naziv (JsonStringEnumConverter bez brojeva).
  static const List<String> _dayJson = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  /// Nazivi dana od ponedjeljka, za naslove kolona i dropdown.
  static const List<String> dayNames = [
    'Ponedjeljak',
    'Utorak',
    'Srijeda',
    'Četvrtak',
    'Petak',
    'Subota',
    'Nedjelja',
  ];

  static int dayFromJson(String value) => _dayJson.indexOf(value) + 1;

  static String dayName(int day) => dayNames[day - 1];

  final int id;
  final int courtId;
  final int day;
  final TimeOfDay start;
  final TimeOfDay end;

  /// Tijelo `CourtScheduleRequest`.
  static Map<String, Object?> requestJson({
    required int courtId,
    required int day,
    required TimeOfDay start,
    required TimeOfDay end,
  }) => {
    'courtId': courtId,
    'dayOfWeek': _dayJson[day - 1],
    'startTime': timeJson(start),
    'endTime': timeJson(end),
  };
}
