import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../../core/theme/app_colors.dart';
import '../data/fees_models.dart';

Future<Uint8List> generateReceiptPdfBytes({
  required ReceiptDetail receipt,
  required String collegeName,
  required String collegeAddress,
  required String collectedBy,
  pw.Document? pdf,
}) async {
  final doc = pdf ?? pw.Document();

  final fontData = await rootBundle.load('assets/fonts/Arial.ttf');
  final ttf = pw.Font.ttf(fontData);

  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a5,
      margin: const pw.EdgeInsets.all(16),
      build: (context) => _buildReceiptPage(
        receipt: receipt,
        collegeName: collegeName,
        collegeAddress: collegeAddress,
        collectedBy: collectedBy,
        font: ttf,
      ),
    ),
  );

  return doc.save();
}

pw.Widget _buildReceiptPage({
  required ReceiptDetail receipt,
  required String collegeName,
  required String collegeAddress,
  required String collectedBy,
  required pw.Font font,
}) {
  final amount = receipt.amount;
  final amountText = _money(amount);
  final amountWords = _amountInWords(amount);
  final paidAt = _fmtDate(receipt.paidAt);
  final modeText = receipt.mode.isNotEmpty ? receipt.mode : 'Cash';
  final refText = receipt.reference != null && receipt.reference!.isNotEmpty
      ? receipt.reference!
      : 'N/A';
  final totalFee = amount;
  final balanceDue = 0.0;

  final studentName = _titleCase(receipt.name);

  final primaryHex = AppColors.primary.value;
  final surfaceAltHex = AppColors.surfaceAlt.value;
  const labelGrey = 0xFF6B6472;
  const borderGrey = 0xFFECE7EE;

  final labelStyle = pw.TextStyle(
    font: font,
    fontSize: 8.5,
    color: PdfColor.fromInt(labelGrey),
  );
  final valueStyle = pw.TextStyle(
    font: font,
    fontSize: 9.5,
    fontWeight: pw.FontWeight.bold,
    color: PdfColor.fromInt(0xFF0F172A),
  );
  final headerWhite = pw.TextStyle(
    font: font,
    fontSize: 10,
    fontWeight: pw.FontWeight.bold,
    color: PdfColors.white,
  );

  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      // ── 1. Header block (primary color) ──
      pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.all(14),
        decoration: pw.BoxDecoration(
          color: PdfColor.fromInt(primaryHex),
          borderRadius: pw.BorderRadius.circular(8),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Text(
              collegeName.isNotEmpty ? collegeName : 'College',
              style: headerWhite.copyWith(
                fontSize: 16,
              ),
              textAlign: pw.TextAlign.center,
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              'FEE RECEIPT',
              style: headerWhite.copyWith(
                fontSize: 13,
                letterSpacing: 1.2,
              ),
              textAlign: pw.TextAlign.center,
            ),
          ],
        ),
      ),
      pw.SizedBox(height: 10),

      // ── 2. Receipt number (left) / date (right) ──
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'Receipt No: ${receipt.receiptNo}',
            style: valueStyle.copyWith(fontSize: 10),
          ),
          pw.Text(
            'Date: $paidAt',
            style: valueStyle.copyWith(fontSize: 10),
          ),
        ],
      ),
      pw.SizedBox(height: 8),

      // ── 3. Details label/value rows with thin dividers ──
      pw.Container(
        width: double.infinity,
        decoration: pw.BoxDecoration(
          border: pw.Border.all(
            color: PdfColor.fromInt(borderGrey),
            width: 0.5,
          ),
          borderRadius: pw.BorderRadius.circular(6),
        ),
        child: pw.Column(
          children: [
            _detailRow('Student Name', studentName, labelStyle, valueStyle),
            _detailDivider(borderGrey),
            _detailRow('Admission No', receipt.admissionNo ?? '—', labelStyle,
                valueStyle),
            _detailDivider(borderGrey),
            _detailRow(
              'Course / Semester',
              '${receipt.course ?? '—'} · ${receipt.semester ?? '—'}',
              labelStyle,
              valueStyle,
            ),
            _detailDivider(borderGrey),
            _detailRow('Academic Year', receipt.academicYear ?? '—', labelStyle,
                valueStyle),
            _detailDivider(borderGrey),
            _detailRow('Payment Mode', modeText, labelStyle, valueStyle),
            _detailDivider(borderGrey),
            _detailRow('Transaction ID', refText, labelStyle, valueStyle),
          ],
        ),
      ),
      pw.SizedBox(height: 10),

      // ── 4. Table: S.No | Particulars | Amount ──
      pw.Table(
        border: pw.TableBorder.all(
          color: PdfColor.fromInt(borderGrey),
          width: 0.5,
        ),
        columnWidths: {
          0: pw.FixedColumnWidth(40),
          1: pw.FlexColumnWidth(3),
          2: pw.FixedColumnWidth(70),
        },
        children: [
          pw.TableRow(
            decoration: pw.BoxDecoration(
              color: PdfColor.fromInt(primaryHex),
            ),
            children: [
              _tableCell('S.No', headerWhite, align: 0),
              _tableCell('Particulars', headerWhite, align: 0),
              _tableCell('Amount', headerWhite, align: 2),
            ],
          ),
          pw.TableRow(
            children: [
              _tableCell('1', valueStyle, align: 0),
              _tableCell('Fee Payment', valueStyle, align: 0),
              _tableCell(amountText, valueStyle, align: 2),
            ],
          ),
        ],
      ),
      pw.SizedBox(height: 8),

      // ── 5. Tinted "Amount paid" row ──
      pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: pw.BoxDecoration(
          color: PdfColor.fromInt(surfaceAltHex),
          borderRadius: pw.BorderRadius.circular(6),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'Amount Paid',
              style: pw.TextStyle(
                font: font,
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
                color: PdfColor.fromInt(primaryHex),
              ),
            ),
            pw.Text(
              amountText,
              style: pw.TextStyle(
                font: font,
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: PdfColor.fromInt(primaryHex),
              ),
            ),
          ],
        ),
      ),
      pw.SizedBox(height: 10),

      // ── 6. Amount in words (Indian numbering) ──
      pw.Container(
        width: double.infinity,
        decoration: pw.BoxDecoration(
          border: pw.Border.all(
            color: PdfColor.fromInt(borderGrey),
            width: 0.5,
          ),
          borderRadius: pw.BorderRadius.circular(6),
        ),
        padding: const pw.EdgeInsets.all(10),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'Amount in Words',
              style: labelStyle.copyWith(fontSize: 9),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              amountWords,
              style: valueStyle.copyWith(fontSize: 10),
            ),
          ],
        ),
      ),
      pw.SizedBox(height: 10),

      // ── 7. Bordered box: Total fee & Balance due ──
      pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.all(12),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(
            color: PdfColor.fromInt(borderGrey),
            width: 1,
          ),
          borderRadius: pw.BorderRadius.circular(8),
        ),
        child: pw.Column(
          children: [
            _summaryRow('Total Fee', _money(totalFee), labelStyle, valueStyle),
            pw.SizedBox(height: 6),
            _summaryRow('Balance Due', _money(balanceDue), labelStyle,
                valueStyle.copyWith(
                  color: PdfColor.fromInt(AppColors.danger.value),
                )),
          ],
        ),
      ),
      pw.SizedBox(height: 16),

      // ── 8. Signature lines ──
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          _signatureBlock('Student / Parent', font),
          _signatureBlock('Cashier', font),
        ],
      ),
      pw.SizedBox(height: 14),

      // Footer note
      pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          'This is a computer-generated receipt.',
          style: pw.TextStyle(
            font: font,
            fontSize: 7.5,
            color: PdfColor.fromInt(labelGrey),
          ),
        ),
      ),
    ],
  );
}

pw.Widget _detailRow(
    String label, String value, pw.TextStyle labelStyle,
    pw.TextStyle valueStyle) {
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(label, style: labelStyle),
        pw.Text(value, style: valueStyle),
      ],
    ),
  );
}

pw.Widget _detailDivider(int hex) {
  return pw.Container(
    height: 0.5,
    color: PdfColor.fromInt(hex),
    margin: const pw.EdgeInsets.symmetric(horizontal: 10),
  );
}

pw.Widget _tableCell(String text, pw.TextStyle style, {int align = 0}) {
  return pw.Container(
    padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 6),
    child: pw.Text(
      text,
      style: style,
      textAlign: align == 2 ? pw.TextAlign.right : pw.TextAlign.left,
    ),
  );
}

pw.Widget _summaryRow(String label, String value, pw.TextStyle labelStyle,
    pw.TextStyle valueStyle) {
  return pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    children: [
      pw.Text(label, style: labelStyle),
      pw.Text(value, style: valueStyle),
    ],
  );
}

pw.Widget _signatureBlock(String role, pw.Font font) {
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Container(
        width: 110,
        height: 1,
        color: PdfColor.fromInt(0xFF0F172A),
        margin: const pw.EdgeInsets.only(bottom: 4),
      ),
      pw.Text(
        role,
        style: pw.TextStyle(
          font: font,
          fontSize: 8.5,
          color: PdfColor.fromInt(0xFF6B6472),
          fontWeight: pw.FontWeight.bold,
        ),
      ),
      pw.Text(
        'Signature',
        style: pw.TextStyle(
          font: font,
          fontSize: 8,
          color: PdfColor.fromInt(0xFF6B6472),
        ),
      ),
    ],
  );
}

String _money(double v) {
  final digits = v.toStringAsFixed(2);
  final parts = digits.split('.');
  final intPart = parts[0];
  final decPart = parts[1];
  final buf = StringBuffer();
  // Indian grouping: first 3 digits from right, then groups of 2.
  for (var i = 0; i < intPart.length; i++) {
    final posFromRight = intPart.length - 1 - i;
    if (i > 0) {
      final addComma = (posFromRight == 3) ||
          (posFromRight > 3 && (posFromRight - 3) % 2 == 0);
      if (addComma) buf.write(',');
    }
    buf.write(intPart[i]);
  }
  return '₹${buf.toString()}.$decPart';
}

String _fmtDate(String iso) {
  if (iso.isEmpty) return '—';
  try {
    final d = DateTime.parse(iso);
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    final yyyy = d.year.toString();
    return '$dd-$mm-$yyyy';
  } catch (_) {
    return iso;
  }
}

String _titleCase(String name) {
  if (name.isEmpty) return name;
  return name
      .split(' ')
      .where((w) => w.isNotEmpty)
      .map((w) => w[0].toUpperCase() + w.substring(1).toLowerCase())
      .join(' ');
}

String _amountInWords(double amount) {
  final n = amount.round();
  if (n == 0) return 'Zero Rupees Only';
  final words = _convertToWords(n);
  return '$words Rupees Only';
}

String _convertToWords(int n) {
  if (n == 0) return '';
  if (n >= 10000000) {
    final crore = n ~/ 10000000;
    final rem = n % 10000000;
    return '${_underThousand(crore)} Crore${rem > 0 ? ' ' : ''}${_convertToWords(rem)}'.trim();
  }
  if (n >= 100000) {
    final lakh = n ~/ 100000;
    final rem = n % 100000;
    return '${_underThousand(lakh)} Lakh${rem > 0 ? ' ' : ''}${_convertToWords(rem)}'.trim();
  }
  if (n >= 1000) {
    final thousand = n ~/ 1000;
    final rem = n % 1000;
    return '${_underThousand(thousand)} Thousand${rem > 0 ? ' ' : ''}${_convertToWords(rem)}'.trim();
  }
  if (n >= 100) {
    final hundred = n ~/ 100;
    final rem = n % 100;
    return '${_underThousand(hundred)} Hundred${rem > 0 ? ' ' : ''}${_convertToWords(rem)}'.trim();
  }
  return _underThousand(n);
}

String _underThousand(int n) {
  if (n == 0) return '';
  const ones = [
    '', 'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven', 'Eight', 'Nine',
    'Ten', 'Eleven', 'Twelve', 'Thirteen', 'Fourteen', 'Fifteen', 'Sixteen',
    'Seventeen', 'Eighteen', 'Nineteen',
  ];
  const tens = [
    '', '', 'Twenty', 'Thirty', 'Forty', 'Fifty', 'Sixty', 'Seventy', 'Eighty', 'Ninety',
  ];
  if (n < 20) return ones[n];
  if (n < 100) {
    final t = n ~/ 10;
    final rem = n % 10;
    return '${tens[t]}${rem > 0 ? ' ' : ''}${ones[rem]}'.trim();
  }
  return '';
}
