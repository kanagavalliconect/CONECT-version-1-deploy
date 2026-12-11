import 'dart:io' show Platform;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DioClient {
  DioClient._();

  static final DioClient instance = DioClient._();

  late final Dio dio;

  final _storage = const FlutterSecureStorage();

  Future<bool>? _refreshFuture;
  bool _init = false;

  // Keep the base URL without /api.
  static String get _baseUrl {
    if (kIsWeb) {
      return 'http://localhost:3000';
    }

    if (Platform.isAndroid) {
      return 'http://10.0.2.2:3000';
    }

    return 'http://localhost:3000';
  }

  // Token helpers for Web and mobile.
  Future<String?> _readToken(String key) async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(key);
    }

    return _storage.read(key: key);
  }

  Future<void> _writeToken(String key, String value) async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, value);
    } else {
      await _storage.write(key: key, value: value);
    }
  }

  Future<void> _deleteAll() async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
    } else {
      await _storage.deleteAll();
    }
  }

  Dio get client {
    if (_init) return dio;

    dio = Dio(
      BaseOptions(
        baseUrl: _baseUrl,
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 20),
        headers: {
          'Content-Type': 'application/json',
        },
      ),
    );

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          // Automatically add /api to every API request.
          // Avoid adding it twice if a caller already includes it.
          final path =
              options.path.startsWith('/') ? options.path : '/${options.path}';

          if (path != '/api' && !path.startsWith('/api/')) {
            options.path = '/api$path';
          }

          final token = await _readToken('access_token');

          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }

          print('API REQUEST: ${options.method} ${options.uri}');

          handler.next(options);
        },
        onError: (error, handler) async {
          final path = error.requestOptions.path;

          final isAuthRequest =
                path.endsWith('/auth/login') ||
                path.endsWith('/auth/google') ||
                path.endsWith('/auth/refresh');
          

          if (error.response?.statusCode == 401 && !isAuthRequest) {
            final refreshed = await (_refreshFuture ??= _doRefresh());

            _refreshFuture = null;

            if (refreshed) {
              final request = error.requestOptions;
              final newToken = await _readToken('access_token');

              request.headers['Authorization'] = 'Bearer $newToken';

              try {
                final response = await dio.fetch(request);
                return handler.resolve(response);
              } on DioException catch (retryError) {
                return handler.next(retryError);
              }
            }
          }

          handler.next(error);
        },
      ),
    );

    _init = true;

    return dio;
  }

  Future<bool> _doRefresh() async {
    try {
      final refresh = await _readToken('refresh_token');

      if (refresh == null || refresh.isEmpty) {
        return false;
      }

      // Refresh also uses the /api prefix.
      final response = await Dio(
        BaseOptions(
          baseUrl: _baseUrl,
          connectTimeout: const Duration(seconds: 20),
          receiveTimeout: const Duration(seconds: 20),
        ),
      ).post(
        '/api/auth/refresh',
        data: {
          'refreshToken': refresh,
        },
      );

      await _writeToken(
        'access_token',
        response.data['accessToken'],
      );

      await _writeToken(
        'refresh_token',
        response.data['refreshToken'],
      );

      return true;
    } catch (error) {
      print('TOKEN REFRESH ERROR: $error');
      await _deleteAll();
      return false;
    }
  }

  Future<String?> getAccessToken() async {
  return _readToken('access_token');
  }

  Future<void> setTokens({
    required String access,
    required String refresh,
  }) async {
    await _writeToken('access_token', access);
    await _writeToken('refresh_token', refresh);
  }

  Future<void> clear() => _deleteAll();

  static Exception handleError(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
        return Exception(
          'Network timeout. Check your connection.',
        );

      case DioExceptionType.connectionError:
        return Exception(
          'Cannot reach server. Is it running?',
        );

      case DioExceptionType.cancel:
        return Exception('Request cancelled.');

      case DioExceptionType.badResponse:
        final code = error.response?.statusCode;

        final message = error.response?.data is Map
            ? (error.response?.data['message']?.toString() ?? '')
            : '';

        if (code == 401) {
          return Exception('Session expired. Please login again.');
        }

        if (code == 403) {
          return Exception("You don't have permission.");
        }

        if (code == 404) {
          return Exception('API endpoint not found.');
        }

        if (code == 429) {
          return Exception('Too many requests. Slow down.');
        }

        if (code != null && code >= 500) {
          return Exception('Server error. Try again later.');
        }

        return Exception(
          message.isNotEmpty ? message : 'Request failed ($code)',
        );

      default:
        return Exception('Something went wrong. Try again.');
    }
  }
}
