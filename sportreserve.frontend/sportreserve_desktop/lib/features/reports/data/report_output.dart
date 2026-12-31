import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:sportreserve_core/sportreserve_core.dart';

import 'report_document.dart';
import 'report_pdf.dart';

/// Izrada PDF-a i njegov izlaz na ekran, u fajl i na štampač. Odvojen je od ekrana, jer dodaci za Windows ne
/// rade u testovima.
class ReportOutput {
  const ReportOutput();

  static const String _extension = '.pdf';

  Future<Uint8List> build(ReportDocument document) =>
      buildReportPdf(document, generatedAt: DateTime.now());

  Widget preview(Uint8List bytes) => PdfPreview(
    build: (_) => bytes,
    initialPageFormat: PdfPageFormat.a4,
    useActions: false,
    scrollViewDecoration: BoxDecoration(color: SrColors.light.neutralContainer),
    onError: (_, _) =>
        const ErrorState(message: 'Pregled izvještaja nije uspio.'),
  );

  /// Vraća `false` kad administrator odustane od izbora mjesta ili od zamjene postojećeg fajla.
  ///
  /// Sistemski dijalog sam pita za zamjenu, ali ne dodaje ekstenziju. Kad je dodamo ovdje, fajl s
  /// punim imenom možda već postoji, pa o zamjeni odlučuje [confirmReplace].
  Future<bool> save(
    Uint8List bytes,
    String fileName, {
    required Future<bool> Function() confirmReplace,
  }) async {
    final location = await getSaveLocation(
      suggestedName: fileName,
      acceptedTypeGroups: const [
        XTypeGroup(label: 'PDF', extensions: ['pdf']),
      ],
    );
    if (location == null) return false;
    var file = File(location.path);
    if (!file.path.toLowerCase().endsWith(_extension)) {
      file = File('${file.path}$_extension');
      if (await file.exists() && !await confirmReplace()) return false;
    }
    await file.writeAsBytes(bytes, flush: true);
    return true;
  }

  /// Otvara sistemski dijalog za štampu.
  Future<void> printDocument(Uint8List bytes, String name) async {
    try {
      await Printing.layoutPdf(
        onLayout: (_) => bytes,
        name: name,
        format: PdfPageFormat.a4,
        dynamicLayout: false,
      );
    } on String catch (message) {
      // Paket grešku štampača baca kao običan tekst, koji `on Exception` ne hvata.
      throw Exception(message);
    }
  }
}

final reportOutputProvider = Provider<ReportOutput>(
  (_) => const ReportOutput(),
);
