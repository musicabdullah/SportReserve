import '../../schedule/data/local_time.dart';

/// Rezervacije po sportu (`ReservationsBySportReportResponse`). Rezervacije koje nikad nisu potvrđene
/// se ne broje, a polja uz [rows] su zbirni red.
class ReservationsBySportReport {
  const ReservationsBySportReport({
    required this.from,
    required this.to,
    required this.rows,
    required this.totalCount,
    required this.activeCount,
    required this.cancelledCount,
    required this.cancelledPercentage,
  });

  factory ReservationsBySportReport.fromJson(Map<String, dynamic> json) =>
      ReservationsBySportReport(
        from: parseDate(json['dateFrom'] as String),
        to: parseDate(json['dateTo'] as String),
        rows: [
          for (final item in json['rows'] as List<dynamic>)
            SportReservations.fromJson(item as Map<String, dynamic>),
        ],
        totalCount: json['totalCount'] as int,
        activeCount: json['activeCount'] as int,
        cancelledCount: json['cancelledCount'] as int,
        cancelledPercentage: json['cancelledPercentage'] as num,
      );

  final DateTime from;
  final DateTime to;
  final List<SportReservations> rows;
  final int totalCount;
  final int activeCount;
  final int cancelledCount;
  final num cancelledPercentage;
}

class SportReservations {
  const SportReservations({
    required this.sportName,
    required this.totalCount,
    required this.activeCount,
    required this.cancelledCount,
    required this.cancelledPercentage,
    required this.sharePercentage,
  });

  factory SportReservations.fromJson(Map<String, dynamic> json) =>
      SportReservations(
        sportName: json['sportName'] as String,
        totalCount: json['totalCount'] as int,
        activeCount: json['activeCount'] as int,
        cancelledCount: json['cancelledCount'] as int,
        cancelledPercentage: json['cancelledPercentage'] as num,
        sharePercentage: json['sharePercentage'] as num,
      );

  final String sportName;
  final int totalCount;

  /// Sve neotkazane, i one s dodatnim statusom ("Nije se pojavio").
  final int activeCount;
  final int cancelledCount;
  final num cancelledPercentage;
  final num sharePercentage;
}

/// Obračunska vrijednost po objektu (`ValueByFacilityReportResponse`); polja uz [rows] su zbirni red.
class ValueByFacilityReport {
  const ValueByFacilityReport({
    required this.from,
    required this.to,
    required this.rows,
    required this.reservationCount,
    required this.totalValue,
    required this.averageValue,
  });

  factory ValueByFacilityReport.fromJson(Map<String, dynamic> json) =>
      ValueByFacilityReport(
        from: parseDate(json['dateFrom'] as String),
        to: parseDate(json['dateTo'] as String),
        rows: [
          for (final item in json['rows'] as List<dynamic>)
            FacilityValue.fromJson(item as Map<String, dynamic>),
        ],
        reservationCount: json['reservationCount'] as int,
        totalValue: json['totalValue'] as num,
        averageValue: json['averageValue'] as num,
      );

  final DateTime from;
  final DateTime to;
  final List<FacilityValue> rows;
  final int reservationCount;
  final num totalValue;
  final num averageValue;
}

class FacilityValue {
  const FacilityValue({
    required this.facilityName,
    required this.cityName,
    required this.reservationCount,
    required this.totalValue,
    required this.averageValue,
    required this.sharePercentage,
  });

  factory FacilityValue.fromJson(Map<String, dynamic> json) => FacilityValue(
    facilityName: json['facilityName'] as String,
    cityName: json['cityName'] as String,
    reservationCount: json['reservationCount'] as int,
    totalValue: json['totalValue'] as num,
    averageValue: json['averageValue'] as num,
    sharePercentage: json['sharePercentage'] as num,
  );

  final String facilityName;
  final String cityName;
  final int reservationCount;
  final num totalValue;
  final num averageValue;
  final num sharePercentage;
}
