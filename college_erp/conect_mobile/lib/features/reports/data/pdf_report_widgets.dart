import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'report_formatters.dart';

// ── Colors ──────────────────────────────────────────────────────────────────
const _maroon = PdfColor.fromInt(0xFF0F172A);
const _maroonTint = PdfColor.fromInt(0xFFF1F5F9);
const _groupRow = PdfColor.fromInt(0xFFE2E8F0);
const _grey = PdfColor.fromInt(0xFF555555);
const _green = PdfColor.fromInt(0xFF2E7D32);
const _red = PdfColor.fromInt(0xFFB3261E);
const _amber = PdfColor.fromInt(0xFFB26A00);
const _blue = PdfColor.fromInt(0xFF1F5FA8);
const _grid = PdfColor.fromInt(0xFFCCCCCC);

PdfColor statusColor(String status) {
  final s = status.toUpperCase();
  if (s.contains('PAID') || s.contains('SUCCESS') || s.contains('REFUND')) return _green;
  if (s.contains('PENDING') || s.contains('PARTIAL') || s.contains('CARRIED')) return _amber;
  if (s.contains('OVERDUE') || s.contains('FAILED') || s.contains('REJECT')) return _red;
  if (s.contains('ACTIVE')) return _blue;
  return _grey;
}

// ── Page header ─────────────────────────────────────────────────────────────
pw.Widget pdfReportHeader({
  required String collegeName,
  required String title,
  required String subtitle,
  required String academicYear,
  required String generatedAt,
}) {
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.center,
    children: [
      pw.Text(collegeName.toUpperCase(),
          style: pw.TextStyle(fontSize: 17, fontWeight: pw.FontWeight.bold, color: _maroon)),
      pw.SizedBox(height: 4),
      pw.Text(title, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: _maroon)),
      pw.SizedBox(height: 2),
      pw.Text(subtitle, style: pw.TextStyle(fontSize: 10, color: _grey)),
      pw.SizedBox(height: 2),
      pw.Text('Academic Year: $academicYear | Generated: $generatedAt',
          style: pw.TextStyle(fontSize: 9, color: _grey)),
      pw.SizedBox(height: 8),
      pw.Divider(thickness: 1, color: _maroon),
      pw.SizedBox(height: 8),
    ],
  );
}

// ── Summary cards row ───────────────────────────────────────────────────────
pw.Widget pdfSummaryCards(List<({String label, String value, PdfColor color})> cards) {
  return pw.Row(
    children: cards.map((c) {
      return pw.Expanded(
        child: pw.Container(
          margin: const pw.EdgeInsets.symmetric(horizontal: 3),
          padding: const pw.EdgeInsets.all(8),
          decoration: pw.BoxDecoration(
            color: _maroonTint,
            border: pw.Border.all(color: _maroon, width: 0.5),
            borderRadius: pw.BorderRadius.circular(6),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(c.label, style: pw.TextStyle(fontSize: 8, color: _grey, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 4),
              pw.Text(c.value, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: c.color)),
            ],
          ),
        ),
      );
    }).toList(),
  );
}

// ── Table builder ───────────────────────────────────────────────────────────
pw.Widget pdfReportTable({
  required List<String> headers,
  required List<List<String>> rows,
  required List<pw.TableColumnWidth> columnWidths,
  int? totalRowIndex,
  List<int>? rightAlignColumns,
}) {
  final ra = rightAlignColumns ?? [];
  return pw.Table(
    border: pw.TableBorder.all(color: _grid, width: 0.25),
    columnWidths: {for (int i = 0; i < columnWidths.length; i++) i: columnWidths[i]},
    children: [
      // Header row
      pw.TableRow(
        repeat: true,
        decoration: const pw.BoxDecoration(color: _maroon),
        children: headers.map((h) => pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: pw.Text(h, style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 8)),
        )).toList(),
      ),
      // Data rows
      ...rows.asMap().entries.map((e) {
        final isTotal = totalRowIndex != null && e.key == totalRowIndex;
        final isZebra = e.key.isEven;
        return pw.TableRow(
          decoration: pw.BoxDecoration(
            color: isTotal ? _maroonTint : (isZebra ? PdfColors.white : _maroonTint),
          ),
          children: e.value.asMap().entries.map((cell) {
            final colIdx = cell.key;
            final isRight = ra.contains(colIdx);
            final style = pw.TextStyle(
              fontSize: 8,
              fontWeight: isTotal ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: isTotal ? _maroon : PdfColors.black,
            );
            return pw.Padding(
              padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
              child: pw.Align(
                alignment: isRight ? pw.Alignment.centerRight : pw.Alignment.centerLeft,
                child: pw.Text(cell.value, style: style),
              ),
            );
          }).toList(),
        );
      }),
    ],
  );
}

// ── Status pill ─────────────────────────────────────────────────────────────
pw.Widget pdfStatusPill(String status) {
  final color = statusColor(status);
  return pw.Container(
    padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: pw.BoxDecoration(
      color: color.shade(0.85),
      borderRadius: pw.BorderRadius.circular(10),
    ),
    child: pw.Text(status, style: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold, color: color)),
  );
}

// ── Signature block ─────────────────────────────────────────────────────────
pw.Widget pdfSignatureBlock() {
  return pw.Padding(
    padding: const pw.EdgeInsets.only(top: 24),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
      children: [
        _sigCol('Prepared by\n(Accounts Office)'),
        _sigCol('Verified by\n(Accountant)'),
        _sigCol('Principal'),
      ],
    ),
  );
}

pw.Widget _sigCol(String label) {
  return pw.Column(
    children: [
      pw.Container(width: 100, height: 1, color: _grid),
      pw.SizedBox(height: 4),
      pw.Text(label, style: pw.TextStyle(fontSize: 8, color: _grey), textAlign: pw.TextAlign.center),
    ],
  );
}

// ── Footer ──────────────────────────────────────────────────────────────────
pw.Widget pdfFooter(String collegeName, String reportName) {
  return pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    children: [
      pw.Text('$collegeName - CONECT ERP - $reportName', style: pw.TextStyle(fontSize: 8, color: _grey)),
      pw.Text('Page', style: pw.TextStyle(fontSize: 8, color: _grey)),
    ],
  );
}

// ── Empty state ─────────────────────────────────────────────────────────────
pw.Widget pdfEmptyState() {
  return pw.Container(
    padding: const pw.EdgeInsets.all(24),
    alignment: pw.Alignment.center,
    child: pw.Text('No records found for the selected filters',
        style: pw.TextStyle(fontSize: 12, color: _grey, fontStyle: pw.FontStyle.italic)),
  );
}

// ── Group header row ────────────────────────────────────────────────────────
pw.Widget pdfGroupHeader(String text) {
  return pw.Container(
    padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
    color: _groupRow,
    child: pw.Text(text, style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: _maroon)),
  );
}

// ── Subtotal row ────────────────────────────────────────────────────────────
pw.TableRow pdfSubtotalRow(List<String> values, {List<int>? rightAlign}) {
  final ra = rightAlign ?? [];
  return pw.TableRow(
    decoration: const pw.BoxDecoration(color: _maroonTint),
    children: values.map((v) {
      final idx = values.indexOf(v);
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        child: pw.Text(v, style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: _maroon)),
      );
    }).toList(),
  );
}