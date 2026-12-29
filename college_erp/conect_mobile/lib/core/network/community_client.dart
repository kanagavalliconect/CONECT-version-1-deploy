import 'dart:io' show Platform;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode, kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dio_client.dart';

/// Client for the shared School/College community API hosted by the School API.
class CommunityClient {
  CommunityClient._();
  static final CommunityClient instance = CommunityClient._();

  final _storage = const FlutterSecureStorage();
  late final Dio dio = Dio(BaseOptions(
    baseUrl: _baseUrl,
    connectTimeout: const Duration(seconds: 20),
    receiveTimeout: const Duration(seconds: 20),
    headers: {'Content-Type': 'application/json'},
  ))..interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await _storage.read(key: 'college_access_token');
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
      onResponse: (response, handler) {
        if (kDebugMode) {
          debugPrint(
            '[Community API] ${response.requestOptions.method} '
            '${response.requestOptions.path} -> ${response.statusCode}',
          );
        }
        handler.next(response);
      },
      onError: (error, handler) async {
        if (kDebugMode) {
          debugPrint(
            '[Community API] ${error.requestOptions.method} '
            '${error.requestOptions.path} -> '
            '${error.response?.statusCode ?? error.type.name}: ${error.message}',
          );
        }
        final alreadyRetried =
            error.requestOptions.extra['retriedAfterRefresh'] == true;
        if (error.response?.statusCode == 401 && !alreadyRetried) {
          final refreshed = await DioClient.instance.refreshAccessToken();
          if (refreshed) {
            final request = error.requestOptions;
            final token = await _storage.read(key: 'college_access_token');
            request.headers['Authorization'] = 'Bearer $token';
            request.extra['retriedAfterRefresh'] = true;
            try {
              return handler.resolve(await dio.fetch(request));
            } on DioException catch (retryError) {
              return handler.next(retryError);
            }
          }
        }
        handler.next(error);
      },
    ));

  Dio get client => dio;

  static String get origin => _baseUrl.replaceFirst(RegExp(r'/api$'), '');

  static String get _baseUrl {
    const configured = String.fromEnvironment('COMMUNITY_API_BASE_URL');
    if (configured.isNotEmpty) return configured;
    if (kIsWeb) return 'http://localhost:3001/api';
    if (Platform.isAndroid) return 'https://pleasant-elegance-production-61b48141.up.railway.app/api';
    return 'http://localhost:3001/api';
  }
}
