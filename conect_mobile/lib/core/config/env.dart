import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb, kReleaseMode;

class Env {
  static const _configuredApiUrl = String.fromEnvironment('API_BASE_URL');

  static String get apiRootUrl {
    if (_configuredApiUrl.isNotEmpty) {
      // DioClient adds /api to every API request. Accept both a server root
      // and a URL that already includes /api in --dart-define configuration.
      return _configuredApiUrl
          .replaceFirst(RegExp(r'/+$'), '')
          .replaceFirst(RegExp(r'/api$', caseSensitive: false), '');
    }
    if (kReleaseMode) {
      return 'https://conect-version-1-deploy-production.up.railway.app';
    }
    if (kIsWeb) return 'http://localhost:3000';
    if (Platform.isAndroid) return 'http://10.0.2.2:3000';
    return 'http://localhost:3000';
  }

  static String get apiBaseUrl {
    return '$apiRootUrl/api';
  }
}
