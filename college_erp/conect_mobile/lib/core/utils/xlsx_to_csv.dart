import 'dart:convert';
import 'dart:typed_data';
import 'package:excel/excel.dart';

/// Converts XLSX bytes into a CSV string (first sheet) so the bulk importer
/// (which parses CSV text) can accept Excel files uploaded by admins.
String xlsxBytesToCsv(Uint8List bytes) {
  final excel = Excel.decodeBytes(bytes);
  if (excel.tables.isEmpty) return '';
  final sheet = excel.tables.values.first;
  final sb = StringBuffer();
  for (final row in sheet.rows) {
    final cells = row.map((c) => _esc(c?.value?.toString() ?? ''));
    sb.writeln(cells.join(','));
  }
  return sb.toString();
}

String _esc(String v) {
  if (v.contains(',') ||
      v.contains('"') ||
      v.contains('\n') ||
      v.contains('\r')) {
    return '"${v.replaceAll('"', '""')}"';
  }
  return v;
}

/// Returns CSV bytes for either a CSV or XLSX upload.
Uint8List toCsvBytes(Uint8List bytes, String filename) {
  if (filename.toLowerCase().endsWith('.xlsx')) {
    return Uint8List.fromList(utf8.encode(xlsxBytesToCsv(bytes)));
  }
  return bytes;
}