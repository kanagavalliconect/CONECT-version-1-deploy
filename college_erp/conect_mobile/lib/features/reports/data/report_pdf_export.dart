import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../fees/data/fees_export.dart';
import 'pdf_report_widgets.dart';
import 'report_formatters.dart';

Future<void> exportReportPdf({
  required String filename,
  required String title,
  required String subtitle,
  required List<String> headers,
  required List<List<String>> rows,
  List<Map<String, String>>? summary,
  String collegeName = 'MIT College of Agriculture and Technology',
  String academicYear = '2026-27',
}) async {
  await sharePdf(
    filename: filename,
    title: title,
    build: (pdf) async {
      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4.landscape,
          margin: const pw.EdgeInsets.only(left: 15 * PdfPageFormat.mm, right: 15 * PdfPageFormat.mm, top: 12 * PdfPageFormat.mm, bottom: 15 * PdfPageFormat.mm),
          build: (context) => [
            pdfReportHeader(
              collegeName: collegeName,
              title: title,
              subtitle: subtitle,
              academicYear: academicYear,
              generatedAt: DateTime.now().toString().split('.')[0],
            ),
            if (summary != null) ...[
              pdfSummaryCards(summary.map((s) => (label: s['label']!, value: s['value']!, color: PdfColors.black)).toList()),
              pw.SizedBox(height: 12),
            ],
            pdfReportTable(
              headers: headers,
              rows: rows,
              columnWidths: List.generate(headers.length, (i) => pw.FlexColumnWidth(1)),
            ),
            pw.SizedBox(height: 12),
            pdfSignatureBlock(),
          ],
          footer: (context) => pdfFooter(collegeName, title),
        ),
      );
      return pdf.save();
    },
  );
}