import 'dart:io';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import 'pdf_report_widgets.dart';

typedef ReportSummaryEntry = ({String label, String value, PdfColor color});

Future<Uint8List> buildAttendanceReportPdf({
  required pw.Document pdf,
  required String collegeName,
  required String academicYear,
  required String title,
  required String subtitle,
  required List<ReportSummaryEntry> summary,
  required List<String> headers,
  required List<List<String>> rows,
}) async {
  pdf.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.only(
        left: 14 * PdfPageFormat.mm,
        right: 14 * PdfPageFormat.mm,
        top: 12 * PdfPageFormat.mm,
        bottom: 16 * PdfPageFormat.mm,
      ),
      build: (context) => [
        pdfReportHeader(
          collegeName: collegeName,
          title: title,
          subtitle: subtitle,
          academicYear: academicYear,
          generatedAt: DateTime.now().toString().split('.')[0],
        ),
        if (summary.isNotEmpty) ...[
          pw.SizedBox(height: 10),
          pdfSummaryCards(summary),
          pw.SizedBox(height: 12),
        ],
        pdfReportTable(
          headers: headers,
          rows: rows,
          columnWidths: List.generate(
            headers.length,
            (_) => const pw.FlexColumnWidth(1),
          ),
        ),
        pw.SizedBox(height: 12),
        pdfSignatureBlock(),
      ],
        footer: (context) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text('$collegeName - CONECT ERP - $title',
                style: pw.TextStyle(fontSize: 8, color: PdfColors.grey)),
            pw.Text(
              'Page ${context.pageNumber} of ${context.pagesCount}',
              style: pw.TextStyle(fontSize: 8, color: PdfColors.grey),
            ),
          ],
        ),
    ),
  );
  return pdf.save();
}

Future<bool> downloadAttendanceReportPdf({
  required String filename,
  required String collegeName,
  required String academicYear,
  required String title,
  required String subtitle,
  required List<ReportSummaryEntry> summary,
  required List<String> headers,
  required List<List<String>> rows,
}) async {
  final pdf = pw.Document();
  final bytes = await buildAttendanceReportPdf(
    pdf: pdf,
    collegeName: collegeName,
    academicYear: academicYear,
    title: title,
    subtitle: subtitle,
    summary: summary,
    headers: headers,
    rows: rows,
  );
  final safeName =
      '${filename.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')}.pdf';
  final path = await FilePicker.saveFile(
    dialogTitle: 'Save attendance report',
    fileName: safeName,
    bytes: bytes,
  );
  return path != null;
}

Future<bool> downloadAttendanceReportExcel({
  required String filename,
  required List<String> headers,
  required List<List<String>> rows,
}) async {
  final workbook = Excel.createExcel();
  final sheet = workbook.sheets.values.first;
  sheet.appendRow(headers.map((h) => TextCellValue(h)).toList());
  for (final row in rows) {
    sheet.appendRow(row.map((cell) => TextCellValue(cell)).toList());
  }
  final bytes = workbook.save();
  if (bytes == null) {
    throw Exception('Excel build failed');
  }
  final safeName =
      '${filename.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')}.xlsx';
  final path = await FilePicker.saveFile(
    dialogTitle: 'Save attendance report',
    fileName: safeName,
    bytes: Uint8List.fromList(bytes),
  );
  return path != null;
}

Future<void> shareAttendanceReportPdf({
  required String filename,
  required String collegeName,
  required String academicYear,
  required String title,
  required String subtitle,
  required List<ReportSummaryEntry> summary,
  required List<String> headers,
  required List<List<String>> rows,
}) async {
  final pdf = pw.Document();
  final bytes = await buildAttendanceReportPdf(
    pdf: pdf,
    collegeName: collegeName,
    academicYear: academicYear,
    title: title,
    subtitle: subtitle,
    summary: summary,
    headers: headers,
    rows: rows,
  );
  final safeName =
      '${filename.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')}.pdf';

  if (kIsWeb) {
    await Share.shareXFiles(
      [
        XFile.fromData(
          bytes,
          name: safeName,
          mimeType: 'application/pdf',
        ),
      ],
      subject: title,
    );
    return;
  }

  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/$safeName');
  await file.writeAsBytes(bytes);
  await Share.shareXFiles(
    [XFile(file.path, mimeType: 'application/pdf')],
    subject: title,
  );
}

Future<void> printAttendanceReport({
  required String collegeName,
  required String academicYear,
  required String title,
  required String subtitle,
  required List<ReportSummaryEntry> summary,
  required List<String> headers,
  required List<List<String>> rows,
}) async {
  Future<Uint8List> build() async {
    final pdf = pw.Document();
    return buildAttendanceReportPdf(
      pdf: pdf,
      collegeName: collegeName,
      academicYear: academicYear,
      title: title,
      subtitle: subtitle,
      summary: summary,
      headers: headers,
      rows: rows,
    );
  }

  final printed = await Printing.layoutPdf(onLayout: (_) async => await build());
  if (!printed) {
    await shareAttendanceReportPdf(
      filename: '${title.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')}_report',
      collegeName: collegeName,
      academicYear: academicYear,
      title: title,
      subtitle: subtitle,
      summary: summary,
      headers: headers,
      rows: rows,
    );
  }
}