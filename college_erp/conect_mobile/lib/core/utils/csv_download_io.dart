import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

Future<void> downloadCsv(String filename, String content) async {
  var name = filename.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
  if (!name.toLowerCase().endsWith('.csv')) {
    name = '$name.csv';
  }
  if (name.isEmpty) name = 'template.csv';

  final bytes = Uint8List.fromList(utf8.encode(content));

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

  final file = File('${dir.path}${Platform.pathSeparator}$name');
  await file.writeAsBytes(bytes, flush: true);
  await Share.shareXFiles(
    [XFile(file.path, mimeType: 'text/csv')],
    subject: name,
  );
}