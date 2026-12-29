import 'package:sportreserve_core/sportreserve_core.dart';

import '../../dashboard/data/dashboard.dart' show formatPercentage;
import '../../schedule/data/local_time.dart';
import 'report.dart';

enum ReportType {
  reservationsBySport(
    'Rezervacije po sportu',
    'Broj, otkazivanja i udio rezervacija po sportu',
    'rezervacije-po-sportu',
    'Nema rezervacija za odabrane parametre.',
  ),
  valueByFacility(
    'Vrijednost rezervacija po objektima',
    'Obračunska vrijednost potvrđenih i završenih rezervacija',
    'vrijednost-po-objektima',
    'Nema rezervacija koje se uračunavaju u vrijednost za odabrane parametre.',
  );

  const ReportType(
    this.title,
    this.description,
    this.fileName,
    this.emptyMessage,
  );

  final String title;
  final String description;
  final String fileName;
  final String emptyMessage;
}

/// Sadržaj izvještaja spreman za ispis. Oba izvještaja imaju isti oblik, pa ih crta isti PDF raspored.
class ReportDocument {
  const ReportDocument({
    required this.type,
    required this.from,
    required this.to,
    required this.cityName,
    required this.columns,
    required this.rows,
    required this.totalRow,
    this.shares = const [],
    this.note,
  });

  factory ReportDocument.reservationsBySport(
    ReservationsBySportReport report, {
    String? cityName,
  }) => ReportDocument(
    type: ReportType.reservationsBySport,
    from: report.from,
    to: report.to,
    cityName: cityName,
    columns: const [
      'Sport',
      'Ukupno',
      'Neotkazane',
      'Otkazane',
      '% otkaz.',
      'Udio',
    ],
    rows: [
      for (final row in report.rows)
        [
          row.sportName,
          '${row.totalCount}',
          '${row.activeCount}',
          '${row.cancelledCount}',
          formatPercentage(row.cancelledPercentage),
          formatPercentage(row.sharePercentage),
        ],
    ],
    totalRow: [
      'Ukupno',
      '${report.totalCount}',
      '${report.activeCount}',
      '${report.cancelledCount}',
      formatPercentage(report.cancelledPercentage),
      _totalShare(report.totalCount),
    ],
    shares: [
      for (final row in report.rows)
        (label: row.sportName, percentage: row.sharePercentage),
    ],
  );

  /// Uz objekat stoji i grad, jer naziv objekta nije jedinstven.
  factory ReportDocument.valueByFacility(
    ValueByFacilityReport report, {
    String? cityName,
  }) => ReportDocument(
    type: ReportType.valueByFacility,
    from: report.from,
    to: report.to,
    cityName: cityName,
    columns: const [
      'Objekat',
      'Broj rezervacija',
      'Ukupna vrijednost',
      'Prosjek',
      'Udio',
    ],
    rows: [
      for (final row in report.rows)
        [
          '${row.facilityName}, ${row.cityName}',
          '${row.reservationCount}',
          PriceText.format(row.totalValue),
          PriceText.format(row.averageValue),
          formatPercentage(row.sharePercentage),
        ],
    ],
    totalRow: [
      'Ukupno',
      '${report.reservationCount}',
      PriceText.format(report.totalValue),
      PriceText.format(report.averageValue),
      _totalShare(report.totalValue),
    ],
    note:
        'Izvještaj prikazuje obračunsku vrijednost rezervacija, a ne ostvareni '
        'prihod niti dokaz izvršenih uplata.',
  );

  final ReportType type;
  final DateTime from;
  final DateTime to;

  /// `null` znači svi gradovi.
  final String? cityName;

  /// Prva kolona je naziv, ostale su brojevi.
  final List<String> columns;
  final List<List<String>> rows;
  final List<String> totalRow;

  /// Grafički prikaz udjela; prazno kad ga izvještaj nema.
  final List<({String label, num percentage})> shares;
  final String? note;

  String get fileName =>
      '${type.fileName}_${dateJson(from)}_${dateJson(to)}.pdf';

  // Zbirni udio nije zbir zaokruženih redova, koji može biti 99,9 ili 100,1.
  static String _totalShare(num total) =>
      formatPercentage(total == 0 ? 0 : 100);
}
