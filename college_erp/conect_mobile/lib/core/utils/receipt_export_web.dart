import 'dart:typed_data';
import 'dart:html' as html;

/// Web: download the receipt file via a browser object URL.
/// (path_provider has no web implementation, so we must not call it here.)
Future<void> exportReceipt(Uint8List bytes, String filename,
    {String mime = 'application/pdf'}) async {
  final blob = html.Blob([bytes], mime);
  final url = html.Url.createObjectUrlFromBlob(blob);
  final anchor = html.AnchorElement(href: url)
    ..download = filename
    ..style.display = 'none';
  html.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  html.Url.revokeObjectUrl(url);
}