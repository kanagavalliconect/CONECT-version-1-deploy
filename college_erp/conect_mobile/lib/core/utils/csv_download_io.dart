import 'dart:io';

void downloadCsv(String filename, String content) {
  final dir = Directory.systemTemp;
  final file = File('${dir.path}${Platform.pathSeparator}$filename');
  file.writeAsStringSync(content);
}