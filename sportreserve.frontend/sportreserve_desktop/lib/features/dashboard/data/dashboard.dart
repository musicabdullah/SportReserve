import 'package:sportreserve_core/sportreserve_core.dart';

import '../../schedule/data/local_time.dart';

/// Pokazatelji za period (`DashboardResponse`). Rezervacije koje nikad nisu potvrđene se ne broje,
/// a [recentReservations] ne zavise od perioda.
class Dashboard {
  const Dashboard({
    required this.from,
    required this.to,
    required this.facilityCount,
    required this.activeFacilityCount,
    required this.courtCount,
    required this.activeCourtCount,
    required this.userCount,
    required this.newUserCount,
    required this.reservationCount,
    required this.cancelledPercentage,
    required this.reservationsByDay,
    required this.reservationsBySport,
    required this.recentReservations,
  });

  factory Dashboard.fromJson(Map<String, dynamic> json) => Dashboard(
    from: parseDate(json['dateFrom'] as String),
    to: parseDate(json['dateTo'] as String),
    facilityCount: json['facilityCount'] as int,
    activeFacilityCount: json['activeFacilityCount'] as int,
    courtCount: json['courtCount'] as int,
    activeCourtCount: json['activeCourtCount'] as int,
    userCount: json['userCount'] as int,
    newUserCount: json['newUserCount'] as int,
    reservationCount: json['reservationCount'] as int,
    cancelledPercentage: json['cancelledPercentage'] as num,
    reservationsByDay: [
      for (final item in json['reservationsByDay'] as List<dynamic>)
        DailyCount.fromJson(item as Map<String, dynamic>),
    ],
    reservationsBySport: [
      for (final item in json['reservationsBySport'] as List<dynamic>)
        SportShare.fromJson(item as Map<String, dynamic>),
    ],
    recentReservations: [
      for (final item in json['recentReservations'] as List<dynamic>)
        Reservation.fromJson(item as Map<String, dynamic>),
    ],
  );

  /// Period na koji se pokazatelji odnose, obje granice uključene.
  final DateTime from;
  final DateTime to;
  final int facilityCount;
  final int activeFacilityCount;
  final int courtCount;
  final int activeCourtCount;
  final int userCount;
  final int newUserCount;
  final int reservationCount;
  final num cancelledPercentage;

  /// Svaki dan perioda redom, i dani bez rezervacija.
  final List<DailyCount> reservationsByDay;

  /// Sportovi s rezervacijama u periodu, od najvećeg broja.
  final List<SportShare> reservationsBySport;
  final List<Reservation> recentReservations;
}

class DailyCount {
  const DailyCount({required this.date, required this.count});

  factory DailyCount.fromJson(Map<String, dynamic> json) => DailyCount(
    date: parseDate(json['date'] as String),
    count: json['count'] as int,
  );

  /// Lokalni dan termina, bez vremena.
  final DateTime date;
  final int count;
}

class SportShare {
  const SportShare({required this.sportName, required this.percentage});

  factory SportShare.fromJson(Map<String, dynamic> json) => SportShare(
    sportName: json['sportName'] as String,
    percentage: json['percentage'] as num,
  );

  final String sportName;
  final num percentage;
}

/// Procenat s jednom decimalom: `7,9%`.
String formatPercentage(num value) =>
    '${value.toStringAsFixed(1).replaceAll('.', ',')}%';
