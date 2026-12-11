import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../core/network/dio_client.dart';

class IdCardPdfService {
  static const _brand = PdfColor(0.298, 0.071, 0.055);
  static const _softWhite = PdfColor(0.88, 0.88, 0.88);
  static const _pageFormat = PdfPageFormat(
    86 * PdfPageFormat.mm,
    54 * PdfPageFormat.mm,
  );

  static Future<Uint8List> _build({
    required String name,
    required String role,
    required String id,
    required String institution,
    required String photoUrl,
    required Map<String, String> details,
  }) async {
    Uint8List? photoBytes;
    if (photoUrl.trim().isNotEmpty) {
      try {
        final response = await DioClient.instance.client.get<List<int>>(
          photoUrl,
          options: Options(responseType: ResponseType.bytes),
        );
        if (response.data != null) {
          photoBytes = Uint8List.fromList(response.data!);
        }
      } catch (_) {
        // The PDF remains usable with an initials portrait if the image fails.
      }
    }

    final pdf = pw.Document();
    pdf.addPage(
      pw.Page(
        pageFormat: _pageFormat,
        margin: pw.EdgeInsets.zero,
        build: (_) => pw.Container(
          margin: const pw.EdgeInsets.all(2),
          padding: const pw.EdgeInsets.all(4),
          decoration: pw.BoxDecoration(
            color: _brand,
            borderRadius: pw.BorderRadius.circular(3),
            border: pw.Border.all(color: PdfColors.grey700, width: 0.5),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(children: [
                pw.Container(
                  width: 7,
                  height: 7,
                  alignment: pw.Alignment.center,
                  decoration: pw.BoxDecoration(
                    color: PdfColors.white,
                    borderRadius: pw.BorderRadius.circular(1),
                  ),
                  child: pw.Text(
                    'C',
                    style: pw.TextStyle(
                      color: _brand,
                      fontSize: 5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
                pw.SizedBox(width: 2),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        institution.isEmpty ? 'CONECT CAMPUS' : institution,
                        maxLines: 1,
                        style: pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 6,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Text(
                        '$role IDENTIFICATION',
                        style: const pw.TextStyle(
                          color: _softWhite,
                          fontSize: 4,
                        ),
                      ),
                    ],
                  ),
                ),
                pw.Text(
                  'ACTIVE',
                  style: pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 4.5,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ]),
              pw.SizedBox(height: 2),
              pw.Divider(color: _softWhite, thickness: 0.4),
              pw.Expanded(
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Container(
                      width: 19,
                      height: 25,
                      alignment: pw.Alignment.center,
                      decoration: pw.BoxDecoration(
                        color: PdfColor(1, 1, 1, 0.18),
                        borderRadius: pw.BorderRadius.circular(1),
                        border:
                            pw.Border.all(color: PdfColors.white, width: 0.6),
                      ),
                      child: photoBytes == null
                          ? pw.Text(
                              name.isEmpty ? '?' : name[0].toUpperCase(),
                              style: pw.TextStyle(
                                color: PdfColors.white,
                                fontSize: 12,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            )
                          : pw.Image(
                              pw.MemoryImage(photoBytes),
                              fit: pw.BoxFit.cover,
                            ),
                    ),
                    pw.SizedBox(width: 3),
                    pw.Expanded(
                      child: pw.Column(
                        mainAxisAlignment: pw.MainAxisAlignment.center,
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            name,
                            maxLines: 1,
                            style: pw.TextStyle(
                              color: PdfColors.white,
                              fontSize: 8,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                          pw.SizedBox(height: 1),
                          pw.Text(
                            '$role ID  $id',
                            maxLines: 1,
                            style: const pw.TextStyle(
                              color: PdfColors.white,
                              fontSize: 4.7,
                            ),
                          ),
                          ...details.entries.take(3).map(
                                (entry) => pw.Padding(
                                  padding: const pw.EdgeInsets.only(top: 1),
                                  child: pw.Text(
                                    '${entry.key}: ${entry.value}',
                                    maxLines: 1,
                                    style: const pw.TextStyle(
                                      color: _softWhite,
                                      fontSize: 4.2,
                                    ),
                                  ),
                                ),
                              ),
                        ],
                      ),
                    ),
                    pw.SizedBox(width: 2),
                    pw.Container(
                      width: 18,
                      height: 18,
                      padding: const pw.EdgeInsets.all(1),
                      color: PdfColors.white,
                      child: pw.BarcodeWidget(
                        barcode: pw.Barcode.qrCode(),
                        data: id.isEmpty ? name : id,
                      ),
                    ),
                  ],
                ),
              ),
              pw.Divider(color: _softWhite, thickness: 0.4),
              pw.Row(children: [
                pw.Expanded(
                  child: pw.Text(
                    'PROPERTY OF ${institution.toUpperCase()}',
                    maxLines: 1,
                    style: const pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 3.7,
                    ),
                  ),
                ),
                pw.Text(
                  'SCAN TO VERIFY',
                  style: const pw.TextStyle(
                    color: _softWhite,
                    fontSize: 3.7,
                  ),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
    return pdf.save();
  }

  static String _fileName(String name, String id) {
    String clean(String value) =>
        value.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return 'Conect_${clean(name.isEmpty ? 'Campus' : name)}_ID_${clean(id.isEmpty ? 'ID' : id)}.pdf';
  }

  static Future<void> printCard(
    BuildContext context, {
    required String name,
    required String role,
    required String id,
    required String institution,
    required String photoUrl,
    required Map<String, String> details,
  }) async {
    try {
      final bytes = await _build(
        name: name,
        role: role,
        id: id,
        institution: institution,
        photoUrl: photoUrl,
        details: details,
      );
      if (!context.mounted) return;
      await Printing.layoutPdf(
        name: _fileName(name, id),
        onLayout: (_) async => bytes,
      );
    } catch (error) {
      if (context.mounted) _message(context, 'Unable to print ID card: $error');
    }
  }

  static Future<void> downloadCard(
    BuildContext context, {
    required String name,
    required String role,
    required String id,
    required String institution,
    required String photoUrl,
    required Map<String, String> details,
  }) async {
    try {
      final bytes = await _build(
        name: name,
        role: role,
        id: id,
        institution: institution,
        photoUrl: photoUrl,
        details: details,
      );
      await FileSaver.instance.saveFile(
        name: _fileName(name, id).replaceFirst(RegExp(r'\.pdf$'), ''),
        bytes: bytes,
        fileExtension: 'pdf',
        mimeType: MimeType.pdf,
      );
      if (context.mounted) _message(context, 'ID card downloaded.');
    } catch (error) {
      if (context.mounted)
        _message(context, 'Unable to download ID card: $error');
    }
  }

  static void _message(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}
