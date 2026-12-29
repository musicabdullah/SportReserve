import 'dart:typed_data';
import 'dart:ui' show Color;

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:sportreserve_core/sportreserve_core.dart';

import '../../dashboard/data/dashboard.dart' show formatPercentage;
import 'report_document.dart';

// Mjere su u tačkama papira (1/72 inča), a ne u pikselima ekrana.
const double _margin = 40;
const double _small = 9;
const double _body = 10;
const double _title = 16;
const double _shareLabelWidth = 130;
const double _shareValueWidth = 44;

// Zadanih 20 strana bi prekinulo izradu vrlo dugog izvještaja.
const int _maxPages = 100;

PdfColor _color(Color color) => PdfColor.fromInt(color.toARGB32());

/// A4 dokument izvještaja (mockup 04): zaglavlje, tabela sa zbirnim redom, udjeli ili napomena i broj strane.
///
/// Font dolazi iz aplikacije, jer ugrađeni PDF fontovi nemaju č, ć i đ.
Future<Uint8List> buildReportPdf(
  ReportDocument report, {
  required DateTime generatedAt,
}) async {
  const colors = SrColors.light;
  final primary = _color(colors.primary);
  final secondary = _color(colors.textSecondary);
  final border = _color(colors.border);
  final document = pw.Document(
    title: report.type.title,
    theme:
        pw.ThemeData.withFont(
          base: pw.Font.ttf(
            await rootBundle.load('assets/fonts/Roboto-Regular.ttf'),
          ),
          bold: pw.Font.ttf(
            await rootBundle.load('assets/fonts/Roboto-Bold.ttf'),
          ),
        ).copyWith(
          defaultTextStyle: pw.TextStyle(
            fontSize: _body,
            color: _color(colors.textPrimary),
          ),
        ),
  );
  final secondaryStyle = pw.TextStyle(fontSize: _small, color: secondary);
  final boldStyle = pw.TextStyle(fontWeight: pw.FontWeight.bold);

  pw.TableRow row(
    List<String> cells, {
    pw.TextStyle? style,
    PdfColor? background,
    bool repeat = false,
  }) => pw.TableRow(
    repeat: repeat,
    verticalAlignment: pw.TableCellVerticalAlignment.middle,
    decoration: pw.BoxDecoration(
      color: background,
      border: pw.Border(bottom: pw.BorderSide(color: border)),
    ),
    children: [
      for (final (index, cell) in cells.indexed)
        pw.Padding(
          padding: const pw.EdgeInsets.all(AppSpacing.sm),
          child: pw.Text(
            cell,
            style: style,
            textAlign: index == 0 ? pw.TextAlign.left : pw.TextAlign.right,
          ),
        ),
    ],
  );

  document.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(_margin),
      maxPages: _maxPages,
      header: (_) => pw.Container(
        margin: const pw.EdgeInsets.only(bottom: AppSpacing.lg),
        padding: const pw.EdgeInsets.only(bottom: AppSpacing.sm),
        decoration: pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(color: primary, width: 2)),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text('SportReserve', style: boldStyle.copyWith(color: primary)),
            pw.Text(
              'Generisano: ${DateFormatter.dateTime(generatedAt)}',
              style: secondaryStyle,
            ),
          ],
        ),
      ),
      footer: (context) => pw.Container(
        margin: const pw.EdgeInsets.only(top: AppSpacing.lg),
        padding: const pw.EdgeInsets.only(top: AppSpacing.sm),
        decoration: pw.BoxDecoration(
          border: pw.Border(top: pw.BorderSide(color: border)),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text('SportReserve · Administracija', style: secondaryStyle),
            pw.Text(
              'Strana ${context.pageNumber} od ${context.pagesCount}',
              style: secondaryStyle,
            ),
          ],
        ),
      ),
      build: (_) => [
        pw.Text(
          'Izvještaj: ${report.type.title}',
          style: boldStyle.copyWith(fontSize: _title),
        ),
        pw.SizedBox(height: AppSpacing.xs),
        pw.Text(
          'Period: ${DateFormatter.date(report.from)} – '
          '${DateFormatter.date(report.to)} · '
          'Grad: ${report.cityName ?? 'svi'}',
          style: secondaryStyle,
        ),
        pw.SizedBox(height: AppSpacing.lg),
        pw.Table(
          columnWidths: {
            for (var i = 0; i < report.columns.length; i++)
              i: pw.FlexColumnWidth(i == 0 ? 2 : 1),
          },
          children: [
            // Zaglavlje se ponavlja na svakoj strani na koju tabela pređe.
            row(
              [for (final column in report.columns) column.toUpperCase()],
              style: secondaryStyle.copyWith(fontWeight: pw.FontWeight.bold),
              background: _color(colors.background),
              repeat: true,
            ),
            for (final cells in report.rows) row(cells),
            row(report.totalRow, style: boldStyle),
          ],
        ),
        if (report.shares.isNotEmpty) ...[
          pw.SizedBox(height: AppSpacing.xl),
          pw.Text('Udio rezervacija po sportu', style: boldStyle),
          pw.SizedBox(height: AppSpacing.sm),
          for (final share in report.shares)
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: pw.Row(
                children: [
                  pw.SizedBox(
                    width: _shareLabelWidth,
                    child: pw.Text(share.label),
                  ),
                  pw.Expanded(
                    child: pw.LinearProgressIndicator(
                      value: share.percentage / 100,
                      minHeight: AppSpacing.sm,
                      valueColor: primary,
                      backgroundColor: border,
                    ),
                  ),
                  pw.SizedBox(
                    width: _shareValueWidth,
                    child: pw.Text(
                      formatPercentage(share.percentage),
                      style: secondaryStyle,
                      textAlign: pw.TextAlign.right,
                    ),
                  ),
                ],
              ),
            ),
        ],
        if (report.note case final note?) ...[
          pw.SizedBox(height: AppSpacing.lg),
          pw.Text('Napomena: $note', style: secondaryStyle),
        ],
      ],
    ),
  );
  return document.save();
}
