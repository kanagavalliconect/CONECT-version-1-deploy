import 'dart:html' as html;
import 'dart:typed_data';

void triggerWebDownload(List<int> bytes, String filename, String mimeType) {
  if (bytes.isEmpty) return;
  try {
    final blob = html.Blob([bytes], mimeType);
    final url = html.Url.createObjectUrlFromBlob(blob);
    final anchor = html.AnchorElement(href: url)
      ..setAttribute('download', filename)
      ..click();
    html.Url.revokeObjectUrl(url);
  } catch (_) {
    // Fallback: use Share if browser download fails
    rethrow;
  }
}
