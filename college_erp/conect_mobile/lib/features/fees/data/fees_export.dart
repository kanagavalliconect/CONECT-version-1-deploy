import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

// Conditional import for web download
import 'web_download_stub.dart' if (dart.library.html) 'web_download_web.dart';

Future<String?> shareCsv({
  required String filename,
  required List<String> headers,
  required List<List<String>> rows,
}) async {
  final buf = StringBuffer();
  String esc(String v) {
    if (v.contains(',') || v.contains('"') || v.contains('\n')) {
      return '"${v.replaceAll('"', '""')}"';
    }
    return v;
  }
  buf.writeln(headers.map(esc).join(','));
  for (final row in rows) {
    buf.writeln(row.map(esc).join(','));
  }
  final content = '\uFEFF${buf.toString()}';
  final bytes = utf8.encode(content);
  final safeName = '${filename.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')}.csv';

  if (kIsWeb) {
    triggerWebDownload(bytes, safeName, 'text/csv');
    await Share.shareXFiles(
      [XFile.fromData(bytes, name: safeName, mimeType: 'text/csv')],
      subject: filename,
    );
    return safeName;
  }

  Directory dir;
  try {
    dir = await getTemporaryDirectory();
  } catch (_) {
    try {
      dir = await getApplicationDocumentsDirectory();
    } catch (_) {
      dir = Directory.current;
    }
  }
  final path = '${dir.path}/$safeName';
  final file = File(path);
  await file.writeAsBytes(bytes);
  await Share.shareXFiles(
    [XFile(path, mimeType: 'text/csv')],
    subject: filename,
  );
  return path;
}

Future<String?> sharePdf({
  required String filename,
  required String title,
  required Future<Uint8List> Function(pw.Document) build,
}) async {
  final pdf = pw.Document();
  Uint8List bytes;
  try {
    bytes = await build(pdf);
  } catch (e) {
    throw Exception('PDF build failed: $e');
  }
  if (bytes.isEmpty) {
    throw Exception('PDF build produced empty bytes');
  }
  final safeName = '${filename.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')}.pdf';

  if (kIsWeb) {
    try {
      triggerWebDownload(bytes, safeName, 'application/pdf');
    } catch (_) {
      await Share.shareXFiles(
        [XFile.fromData(bytes, name: safeName, mimeType: 'application/pdf')],
        subject: filename,
      );
    }
    return safeName;
  }

  Directory dir;
  try {
    dir = await getTemporaryDirectory();
  } catch (_) {
    try {
      dir = await getApplicationDocumentsDirectory();
    } catch (_) {
      dir = Directory.current;
    }
  }
  final path = '${dir.path}/$safeName';
  final file = File(path);
  try {
    await file.writeAsBytes(bytes);
  } catch (e) {
    throw Exception('File write failed: $e');
  }
  try {
    await Share.shareXFiles(
      [XFile(path, mimeType: 'application/pdf')],
      subject: filename,
    );
  } catch (e) {
    throw Exception('Share failed: $e');
  }
  return path;
}

pw.Widget pdfHeader(String title, {String? subtitle}) {
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Text(title,
          style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
      if (subtitle != null)
        pw.Text(subtitle,
            style: pw.TextStyle(fontSize: 12, color: PdfColors.grey600)),
      pw.Text('Generated: ${DateTime.now().toString().split('.')[0]}',
          style: pw.TextStyle(fontSize: 10, color: PdfColors.grey500)),
      pw.SizedBox(height: 8),
      pw.Divider(thickness: 1),
      pw.SizedBox(height: 8),
    ],
  );
}

pw.Widget pdfTable({
  required List<String> headers,
  required List<List<String>> rows,
  List<double>? columnWidths,
}) {
  return pw.TableHelper.fromTextArray(
    headers: headers,
    data: rows,
    columnWidths: columnWidths != null
        ? {for (int i = 0; i < columnWidths.length; i++) i: pw.FixedColumnWidth(columnWidths[i])}
        : null,
    headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
    cellStyle: pw.TextStyle(fontSize: 8),
    headerDecoration: pw.BoxDecoration(color: PdfColors.grey200),
    cellAlignment: pw.Alignment.centerLeft,
    headerAlignment: pw.Alignment.centerLeft,
    border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
  );
}

pw.Widget pdfSummary(Map<String, String> summary) {
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: summary.entries.map((e) {
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2),
        child: pw.Row(
          children: [
            pw.SizedBox(
              width: 150,
              child: pw.Text(e.key,
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9)),
            ),
            pw.Text(e.value, style: pw.TextStyle(fontSize: 9)),
          ],
        ),
      );
    }).toList(),
  );
}