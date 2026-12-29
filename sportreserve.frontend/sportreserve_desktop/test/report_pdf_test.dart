import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sportreserve_core/sportreserve_core.dart';
import 'package:sportreserve_desktop/features/reports/data/report.dart';
import 'package:sportreserve_desktop/features/reports/data/report_document.dart';
import 'package:sportreserve_desktop/features/reports/data/report_pdf.dart';

import 'support/report_fixtures.dart';

ReportDocument _sports() => ReportDocument.reservationsBySport(
  ReservationsBySportReport.fromJson(sportReportJson()),
  cityName: 'Goražde',
);

ReportDocument _facilities({int rowCount = 1}) =>
    ReportDocument.valueByFacility(
      ValueByFacilityReport.fromJson(facilityReportJson(rowCount: rowCount)),
    );

Future<Uint8List> _build(ReportDocument document) =>
    buildReportPdf(document, generatedAt: DateTime(2026, 12, 29, 10, 24));

int _pageCount(Uint8List pdf) =>
    RegExp(r'/Type\s*/Page\b').allMatches(latin1.decode(pdf)).length;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initializeAppFormatting);

  test('izvještaj po sportu ima zbirni red i udjele, bez napomene', () {
    final document = _sports();

    expect(document.rows, [
      ['Mali fudbal', '4', '3', '1', '25,0%', '66,7%'],
      ['Košarka', '2', '2', '0', '0,0%', '33,3%'],
    ]);
    expect(document.totalRow, ['Ukupno', '6', '5', '1', '16,7%', '100,0%']);
    expect(document.shares.map((share) => share.percentage), [66.7, 33.3]);
    expect(document.note, isNull);
    expect(
      document.fileName,
      'rezervacije-po-sportu_2026-12-01_2026-12-31.pdf',
    );
  });

  test('izvještaj po objektima ima grad, iznose i napomenu, bez udjela', () {
    final document = _facilities();

    expect(document.rows.single, [
      'Teniski klub Đurđevik Žepče, Žepče',
      '3',
      '1.234,50 KM',
      '411,50 KM',
      '100,0%',
    ]);
    expect(document.totalRow, [
      'Ukupno',
      '3',
      '1.234,50 KM',
      '411,50 KM',
      '100,0%',
    ]);
    expect(document.shares, isEmpty);
    expect(document.note, contains('a ne ostvareni prihod'));
  });

  test('bez vrijednosti je i zbirni udio nula', () {
    final document = ReportDocument.valueByFacility(
      ValueByFacilityReport.fromJson({
        ...facilityReportJson(),
        'totalValue': 0,
      }),
    );

    expect(document.totalRow.last, '0,0%');
  });

  test('oba izvještaja stanu na jednu stranu', () async {
    expect(_pageCount(await _build(_sports())), 1);
    expect(_pageCount(await _build(_facilities())), 1);
  });

  test('duga tabela ide na više strana', () async {
    expect(_pageCount(await _build(_facilities(rowCount: 80))), greaterThan(1));
  });
}
