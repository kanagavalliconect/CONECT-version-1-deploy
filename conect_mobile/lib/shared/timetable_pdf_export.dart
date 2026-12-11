import 'package:pdf/pdf.dart';
import 'package:flutter/material.dart' show Color;
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

Future<void> exportTimetablePdf({
  required String title,
  required String subtitle,
  required List<String> headers,
  required List<List<String>> rows,
  required String fileName,
  Color? primaryColor,
}) async {
  final headerColor = primaryColor?.toARGB32() ?? 0xFF0F172A;
  final document = pw.Document();
  document.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4.landscape,
    margin: const pw.EdgeInsets.all(28),
    build: (_) => [
      pw.Text(title, style: pw.TextStyle(fontSize: 21, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 4),
      pw.Text(subtitle, style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
      pw.SizedBox(height: 18),
      pw.TableHelper.fromTextArray(
        headers: headers,
        data: rows,
        headerDecoration: pw.BoxDecoration(color: PdfColor.fromInt(headerColor)),
        headerStyle: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 9),
        cellStyle: const pw.TextStyle(fontSize: 9),
        cellPadding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
        oddRowDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFFF5F5F5)),
      ),
    ],
  ));
  await Printing.layoutPdf(name: fileName, onLayout: (_) async => document.save());
}
