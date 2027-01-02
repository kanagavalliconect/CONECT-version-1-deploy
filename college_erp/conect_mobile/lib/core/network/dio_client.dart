import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode, kIsWeb;
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class DioClient {
  DioClient._();
  static final DioClient instance = DioClient._();

  static String categorize(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
        return 'CONNECT_TIMEOUT';
      case DioExceptionType.sendTimeout:
        return 'SEND_TIMEOUT';
      case DioExceptionType.receiveTimeout:
        return 'RECEIVE_TIMEOUT';
      case DioExceptionType.connectionError:
        return 'CONNECTION_ERROR';
      case DioExceptionType.badCertificate:
        return 'SSL_ERROR';
      case DioExceptionType.transformTimeout:
        return 'TRANSFORM_TIMEOUT';
      case DioExceptionType.badResponse:
        return 'HTTP_${e.response?.statusCode ?? 'NO_STATUS'}';
      case DioExceptionType.cancel:
        return 'CANCELLED';
      case DioExceptionType.unknown:
        return 'UNKNOWN';
    }
  }

  static String describe(DioException e) {
    final status = e.response?.statusCode?.toString() ?? 'none';
    final path = e.requestOptions.path;
    final method = e.requestOptions.method;
    final underlying = e.error?.toString() ?? '';
    final msg = e.message ?? underlying;
    final base = '[${(e.type.name).toUpperCase()}] $method $path -> status=$status';
    return underlying.isNotEmpty && underlying != msg
        ? '$base | $msg | $underlying'
        : '$base | $msg';
  }

  static String friendly(DioException e) {
    final underlying = (e.error?.toString() ?? '').toLowerCase();
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return 'Network timeout. Check your connection.';
      case DioExceptionType.connectionError:
        if (underlying.contains('failed host lookup') ||
            underlying.contains('no such host') ||
            underlying.contains('nodns') ||
            underlying.contains('name resolution')) {
          return 'DNS resolution failed. Check internet/VPN/Private DNS.';
        }
        if (underlying.contains('certificate') ||
            underlying.contains('handshake') ||
            underlying.contains('ssl') ||
            underlying.contains('tls')) {
          return 'SSL/TLS certificate error. Check device date/time and network.';
        }
        if (underlying.contains('connection refused')) {
          return 'Connection refused. Server not reachable on that network.';
        }
        return 'Cannot reach server. Check your connection.';
      case DioExceptionType.badCertificate:
        return 'SSL/TLS certificate error. Check device date/time and network.';
      case DioExceptionType.transformTimeout:
        return 'Network timeout. Check your connection.';
      case DioExceptionType.badResponse:
        final code = e.response?.statusCode;
        final msg = e.response?.data is Map
            ? (e.response?.data['message']?.toString() ?? '')
            : '';
        if (code == 401) return msg.isNotEmpty ? msg : 'Session expired. Please login again.';
        if (code == 403) return 'You don\'t have permission.';
        if (code == 404) return 'Not found.';
        if (code == 429) return 'Too many requests. Slow down.';
        if (code != null && code >= 500) return 'Server error. Try again later.';
        return 'Request failed ($code)';
      case DioExceptionType.cancel:
        return 'Request cancelled.';
      case DioExceptionType.unknown:
        return 'Something went wrong. Try again.';
    }
  }

  static void logError(DioException e) => print('[NETWORK ERR] ${describe(e)}');

  late final Dio dio;
  final _storage = const FlutterSecureStorage();
  Future<bool>? _refreshFuture;
  bool _init = false;

  static String get _baseUrl {
    const configured = String.fromEnvironment('COLLEGE_API_BASE_URL');
    if (configured.isNotEmpty) return configured;
    if (kIsWeb) return 'http://localhost:3001/api';
    if (Platform.isAndroid) return 'https://pleasant-elegance-production-61b48141.up.railway.app/api';
    return 'http://localhost:3001/api';
  }

  /// Origin (scheme + host + port) without the `/api` suffix.
  /// Used to build absolute URLs for static assets (e.g. uploaded feed images)
  /// so they resolve to the same host the API uses on each platform.
  static String get origin => _baseUrl.replaceFirst(RegExp(r'/api$'), '');

  Dio get client {
    if (_init) return dio;
    print('[NETWORK] baseUrl=$_baseUrl');
    dio = Dio(BaseOptions(
      baseUrl: _baseUrl,
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 20),
      headers: {'Content-Type': 'application/json'},
    ));

    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await _storage.read(key: 'college_access_token');
        if (token != null) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
      onResponse: (response, handler) {
        if (kDebugMode) {
          debugPrint(
            '[College API] ${response.requestOptions.method} '
            '${response.requestOptions.path} -> ${response.statusCode}',
          );
        }
        handler.next(response);
      },
      onError: (error, handler) async {
        logError(error);
        final isAuthRequest = error.requestOptions.path.endsWith('/auth/login') ||
            error.requestOptions.path.endsWith('/auth/refresh');
        final alreadyRetried =
            error.requestOptions.extra['retriedAfterRefresh'] == true;
        if (error.response?.statusCode == 401 &&
            !isAuthRequest &&
            !alreadyRetried) {
          final refreshed = await refreshAccessToken();
          if (refreshed) {
            final req = error.requestOptions;
            final newToken = await _storage.read(key: 'college_access_token');
            req.headers['Authorization'] = 'Bearer $newToken';
            req.extra['retriedAfterRefresh'] = true;
            try {
              final response = await dio.fetch(req);
              return handler.resolve(response);
            } catch (e) {
              return handler.next(e as DioException);
            }
          }
        }
        handler.next(error);
      },
    ));
    _init = true;
    return dio;
  }

  Future<bool> _doRefresh() async {
    try {
      final refresh = await _storage.read(key: 'college_refresh_token');
      if (refresh == null) return false;
      final res = await Dio(BaseOptions(baseUrl: _baseUrl))
          .post('/auth/refresh', data: {'refreshToken': refresh});
      await _storage.write(key: 'college_access_token', value: res.data['accessToken']);
      await _storage.write(key: 'college_refresh_token', value: res.data['refreshToken']);
      return true;
    } catch (_) {
      await _storage.delete(key: 'college_access_token');
      await _storage.delete(key: 'college_refresh_token');
      return false;
    }
  }

  /// Refresh once and share the result across concurrent College API clients.
  Future<bool> refreshAccessToken() async {
    final pending = _refreshFuture ??= _doRefresh();
    try {
      return await pending;
    } finally {
      if (identical(_refreshFuture, pending)) _refreshFuture = null;
    }
  }

  Future<void> setTokens({
    required String access,
    required String refresh,
  }) async {
    await _storage.write(key: 'college_access_token', value: access);
    await _storage.write(key: 'college_refresh_token', value: refresh);
  }

  Future<void> clear() async {
    await _storage.delete(key: 'college_access_token');
    await _storage.delete(key: 'college_refresh_token');
  }

  // ─── NEW: repositories call this ─────────────────────────────
  /// Convert a DioException into a human-readable Exception.
  /// Your repositories do `throw DioClient.handleError(e)` — this is it.
  static Exception handleError(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
        return Exception('Network timeout. Check your connection.');
      case DioExceptionType.connectionError:
        return Exception(friendly(e));
      case DioExceptionType.cancel:
        return Exception('Request cancelled.');
      case DioExceptionType.badResponse:
        final code = e.response?.statusCode;
        final msg = e.response?.data is Map
            ? (e.response?.data['message']?.toString() ?? '')
            : '';
        if (code == 401) {
          return Exception(
            msg.isNotEmpty ? msg : 'Session expired. Please login again.',
          );
        }
        if (code == 403) return Exception('You don\'t have permission.');
        if (code == 404) return Exception('Not found.');
        if (code == 429) return Exception('Too many requests. Slow down.');
        if (code != null && code >= 500) {
          return Exception('Server error. Try again later.');
        }
        return Exception(msg.isNotEmpty ? msg : 'Request failed ($code)');
      default:
        return Exception('Something went wrong. Try again.');
    }
  }
}
