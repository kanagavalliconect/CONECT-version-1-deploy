import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/network/dio_client.dart';
import 'exam_models.dart';

/// Builds a print-ready Hall Ticket PDF from the student's real published
/// exam schedule. Returns the PDF bytes for download / share.
Future<Uint8List> buildHallTicketPdf({
  required String collegeName,
  String? collegeLogoUrl,
  required String studentName,
  required String registerNumber,
  String? course,
  String? department,
  String? academicYear,
  int? semester,
  required String examName,
  required List<StudentExam> papers,
  String? centre,
}) async {
  final doc = pw.Document();

  const maroon = PdfColor.fromInt(0xFF0F172A);
  const maroonDark = PdfColor.fromInt(0xFF0F172A);
  const maroonLight = PdfColor.fromInt(0xFF1E293B);
  const surfaceAlt = PdfColor.fromInt(0xFFF1F5F9);
  const border = PdfColor.fromInt(0xFFE2E8F0);
  const textPrimary = PdfColor.fromInt(0xFF0F172A);
  const textMuted = PdfColor.fromInt(0xFF6B5D57);

  Uint8List? logoBytes;
  if (collegeLogoUrl != null && collegeLogoUrl.isNotEmpty) {
    try {
      final res = await DioClient.instance.client.get<List<int>>(
        collegeLogoUrl,
        options: Options(responseType: ResponseType.bytes),
      );
      final data = res.data;
      if (data != null && data.isNotEmpty) {
        logoBytes = Uint8List.fromList(data);
      }
    } catch (_) {
      // Logo is optional — ignore failures.
    }
  }

  pw.Widget kv(String k, String v) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.SizedBox(
              width: 110,
              child: pw.Text(k,
                  style: pw.TextStyle(
                      fontSize: 10,
                      fontWeight: pw.FontWeight.bold,
                      color: textMuted)),
            ),
            pw.Expanded(
              child: pw.Text(v.isEmpty ? '—' : v,
                  style: pw.TextStyle(
                      fontSize: 10.5,
                      fontWeight: pw.FontWeight.bold,
                      color: textPrimary)),
            ),
          ],
        ),
      );

  final sorted = [...papers]
    ..sort((a, b) {
      final d = a.examDate.compareTo(b.examDate);
      return d != 0 ? d : a.startTime.compareTo(b.startTime);
    });

  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(26),
      build: (context) {
        return pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            // Header
            pw.Container(
              padding: const pw.EdgeInsets.all(16),
              decoration: pw.BoxDecoration(
                gradient: const pw.LinearGradient(
                  colors: [maroonDark, maroon, maroonLight],
                  begin: pw.Alignment.topLeft,
                  end: pw.Alignment.bottomRight,
                ),
                borderRadius: pw.BorderRadius.circular(12),
              ),
              child: pw.Row(
                children: [
                  if (logoBytes != null)
                    pw.Container(
                      width: 46,
                      height: 46,
                      margin: const pw.EdgeInsets.only(right: 12),
                      child: pw.Image(pw.MemoryImage(logoBytes),
                          fit: pw.BoxFit.contain),
                    ),
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(collegeName,
                            style: pw.TextStyle(
                                color: PdfColors.white,
                                fontSize: 15,
                                fontWeight: pw.FontWeight.bold)),
                        pw.SizedBox(height: 3),
                        pw.Text('EXAMINATION HALL TICKET',
                            style: pw.TextStyle(
                                color: PdfColors.white,
                                fontSize: 10.5,
                                fontWeight: pw.FontWeight.bold,
                                letterSpacing: 1.1)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 16),
            // Student details
            kv('Student Name', studentName),
            kv('Register Number', registerNumber),
            if (course != null) kv('Course', course),
            if (department != null) kv('Department', department),
            if (academicYear != null) kv('Academic Year', academicYear),
            if (semester != null) kv('Semester', '$semester'),
            kv('Examination', examName),
            if (centre != null) kv('Exam Centre', centre),
            pw.SizedBox(height: 12),
            pw.Divider(color: border, thickness: 0.8),
            pw.SizedBox(height: 8),
            pw.Text('Subject-wise Schedule',
                style: pw.TextStyle(
                    fontSize: 11.5,
                    fontWeight: pw.FontWeight.bold,
                    color: maroon)),
            pw.SizedBox(height: 6),
            // Schedule table
            pw.TableHelper.fromTextArray(
              headers: const ['#', 'Subject', 'Date', 'Time', 'Hall'],
              headerDecoration:
                  const pw.BoxDecoration(color: maroon, borderRadius: pw.BorderRadius.all(pw.Radius.circular(4))),
              headerStyle: pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: 9.5,
                  fontWeight: pw.FontWeight.bold),
              cellStyle: pw.TextStyle(fontSize: 9.5, color: textPrimary),
              cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              columnWidths: const {
                0: pw.FixedColumnWidth(24),
                1: pw.FlexColumnWidth(3),
                2: pw.FlexColumnWidth(2),
                3: pw.FlexColumnWidth(2),
                4: pw.FlexColumnWidth(1.4),
              },
              data: [
                for (int i = 0; i < sorted.length; i++)
                  [
                    '${i + 1}',
                    '${sorted[i].subjectName ?? ''} ${sorted[i].subjectCode != null && sorted[i].subjectCode!.isNotEmpty ? '(${sorted[i].subjectCode})' : ''}'.trim(),
                    _fmtDate(sorted[i].examDate),
                    '${sorted[i].startTime}${sorted[i].endTime.isNotEmpty ? '–${sorted[i].endTime}' : ''}',
                    sorted[i].room ?? '—',
                  ],
              ],
            ),
            pw.SizedBox(height: 14),
            pw.Text('Important Instructions',
                style: pw.TextStyle(
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                    color: maroon)),
            pw.SizedBox(height: 4),
            for (final line in _instructions)
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 2),
                child: pw.Text('• $line',
                    style: pw.TextStyle(fontSize: 9, color: textMuted)),
              ),
            pw.Spacer(),
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(8),
              color: surfaceAlt,
              child: pw.Text(
                'Computer-generated hall ticket · Carry a valid photo ID to the exam hall.',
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

const _instructions = [
  'Report to the exam hall at least 30 minutes before the start time.',
  'Carry this hall ticket and a valid college photo ID.',
  'Mobile phones and electronic devices are not allowed inside the hall.',
  'Follow all instructions given by the invigilator.',
];

String _fmtDate(String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  const m = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];
  return '${d.day.toString().padLeft(2, '0')} ${m[d.month - 1]} ${d.year}';
}
