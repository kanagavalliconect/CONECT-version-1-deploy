/// Cross-platform receipt export.
/// Web: triggers a browser download (no path_provider plugin needed).
/// Mobile/Desktop: writes a temp file and opens the share sheet.
export 'receipt_export_io.dart' if (dart.library.html) 'receipt_export_web.dart';