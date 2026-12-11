import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../features/student/data/student_dashboard_model.dart';

/// Builds a real, print-ready PDF fee receipt that mirrors the on-screen
/// receipt layout (maroon header, student details, fee breakdown, status).
/// Returns the PDF bytes so the caller can share/download it.
Future<Uint8List> buildFeeReceiptPdf({
  required StudentFeeItem item,
  StudentProfile? profile,
}) async {
  final doc = pw.Document();

  const maroon = PdfColor.fromInt(0xFF0F172A);
  const maroonDark = PdfColor.fromInt(0xFF0F172A);
  const maroonLight = PdfColor.fromInt(0xFF1E293B);
  const surfaceAlt = PdfColor.fromInt(0xFFF1F5F9);
  const border = PdfColor.fromInt(0xFFE2E8F0);
  const textPrimary = PdfColor.fromInt(0xFF0F172A);
  const textMuted = PdfColor.fromInt(0xFF64748B);
  const success = PdfColor.fromInt(0xFF3B5B7A);
  const danger = PdfColor.fromInt(0xFFB71C1C);

  final isPaid = item.status.toUpperCase() == 'PAID' ||
      (item.amount > 0 && item.paidAmount >= item.amount);
  final statusColor = isPaid ? success : danger;
  final due = item.due;

  final college = (profile?.college?.name.isNotEmpty ?? false)
      ? profile!.college!.name
      : 'College';
  final studentName =
      (profile?.name.isNotEmpty ?? false) ? profile!.name : 'Student';
  final studentId = profile?.studentId;

  final receiptNo = item.id.length > 8
      ? item.id.substring(item.id.length - 8).toUpperCase()
      : item.id;

  String inr(int amount) {
    final s = amount.toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return '₹$buf';
  }

  pw.Widget row(String label, String value, {PdfColor? valueColor}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 3),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            child: pw.Text(label,
                style: pw.TextStyle(
                    fontSize: 10.5,
                    fontWeight: pw.FontWeight.bold,
                    color: textMuted)),
          ),
          pw.SizedBox(width: 12),
          pw.Text(value,
              style: pw.TextStyle(
                  fontSize: 11.5,
                  fontWeight: pw.FontWeight.bold,
                  color: valueColor ?? textPrimary)),
        ],
      ),
    );
  }

  pw.Widget divider() => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 6),
        child: pw.Divider(color: border, thickness: 0.8),
      );

  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a5,
      margin: const pw.EdgeInsets.all(24),
      build: (context) {
        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            // Header
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(18),
              decoration: pw.BoxDecoration(
                gradient: const pw.LinearGradient(
                  colors: [maroonDark, maroon, maroonLight],
                  begin: pw.Alignment.topLeft,
                  end: pw.Alignment.bottomRight,
                ),
                borderRadius: pw.BorderRadius.circular(14),
              ),
              child: pw.Column(
                children: [
                  pw.Text(college,
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 15,
                          fontWeight: pw.FontWeight.bold)),
                  pw.SizedBox(height: 4),
                  pw.Text('FEE PAYMENT RECEIPT',
                      style: pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 10,
                          fontWeight: pw.FontWeight.bold,
                          letterSpacing: 1.2)),
                ],
              ),
            ),
            pw.SizedBox(height: 18),
            // Receipt meta
            row('Receipt No', receiptNo),
            row('Date', _today()),
            divider(),
            // Student
            row('Student', studentName),
            if (studentId != null && studentId.isNotEmpty)
              row('Student ID', studentId),
            divider(),
            // Fee
            row('Fee Type', item.feeType),
            row('Academic Year', item.academicYear),
            row('Semester', '${item.semester}'),
            divider(),
            // Amounts
            row('Total Amount', inr(item.amount)),
            row('Paid Amount', inr(item.paidAmount), valueColor: success),
            row('Balance Due', inr(due),
                valueColor: due > 0 ? danger : success),
            pw.SizedBox(height: 14),
            // Status badge
            pw.Center(
              child: pw.Container(
                padding:
                    const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: pw.BoxDecoration(
                  color: statusColor,
                  borderRadius: pw.BorderRadius.circular(20),
                ),
                child: pw.Text(isPaid ? 'PAID' : 'PENDING',
                    style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                        letterSpacing: 1)),
              ),
            ),
            pw.Spacer(),
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(10),
              color: surfaceAlt,
              child: pw.Text(
                'Computer-generated receipt · This is a system record.',
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(fontSize: 8.5, color: textMuted),
              ),
            ),
          ],
        );
      },
    ),
  );

  return doc.save();
}

String _today() {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];
  final d = DateTime.now();
  return '${d.day.toString().padLeft(2, '0')} ${months[d.month - 1]} ${d.year}';
}
