
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;

class Env {
  static String get apiBaseUrl {
    if (kIsWeb) return 'http://localhost:3001/api';
    if (Platform.isAndroid) return 'https://pleasant-elegance-production-61b48141.up.railway.app/api';
    return 'http://localhost:3001/api';
  }
}
