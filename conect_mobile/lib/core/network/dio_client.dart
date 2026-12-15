import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/env.dart';

class UserFacingNetworkException implements Exception {
  final String message;

  const UserFacingNetworkException(this.message);

  @override
  String toString() => message;
}

/// Keeps uncaught network failures readable when a screen displays the error
/// directly instead of passing it through `handleError`.
class UserFriendlyDioException extends DioException {
  UserFriendlyDioException.from(DioException source)
      : super(
          requestOptions: source.requestOptions,
          response: source.response,
          type: source.type,
          error: source.error,
          stackTrace: source.stackTrace,
          message: source.message,
        );

  @override
  String toString() {
    final message = DioClient.handleError(this).toString();
    final status = response?.statusCode;
    if (status != null && !message.contains(status.toString())) {
      return '$message (HTTP $status)';
    }
    return message;
  }
}

class DioClient {
  DioClient._();

  static final DioClient instance = DioClient._();

  late final Dio dio;

  final _storage = const FlutterSecureStorage();

  Future<bool>? _refreshFuture;
  bool _init = false;

  // Keep the base URL without /api.
  static String get _baseUrl {
    return Env.apiRootUrl;
  }

  // ============================================================
  // TOKEN STORAGE HELPERS
  // ============================================================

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

  // Remove ONLY authentication tokens.
  // Do not delete unrelated SharedPreferences or secure storage data.
  Future<void> _clearTokens() async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();

      await prefs.remove('access_token');
      await prefs.remove('refresh_token');
    } else {
      await _storage.delete(key: 'access_token');
      await _storage.delete(key: 'refresh_token');
    }
  }

  // ============================================================
  // DIO CLIENT
  // ============================================================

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
          // Avoid adding it twice if the caller already includes it.
          final path =
              options.path.startsWith('/') ? options.path : '/${options.path}';

          if (path != '/api' && !path.startsWith('/api/')) {
            options.path = '/api$path';
          }

          // Skip automatic token lookup. Callers may still supply an explicit
          // Authorization header when revoking a session after local cleanup.
          if (options.extra['skipAuth'] == true) {
            if (options.headers['Authorization'] == null) {
              options.headers.remove('Authorization');
            }
            handler.next(options);
            return;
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

          final isAuthRequest = path.endsWith('/auth/login') ||
              path.endsWith('/auth/google') ||
              path.endsWith('/auth/refresh') ||
              path.endsWith('/auth/logout');

          // Prevent repeated refresh attempts for the same request.
          final alreadyRetried = error.requestOptions.extra['retried'] == true;

          if (error.response?.statusCode == 401 &&
              !isAuthRequest &&
              !alreadyRetried) {
            try {
              final refreshed = await (_refreshFuture ??= _doRefresh());

              _refreshFuture = null;

              if (refreshed) {
                final request = error.requestOptions;

                request.extra['retried'] = true;

                final newToken = await _readToken('access_token');

                if (newToken != null && newToken.isNotEmpty) {
                  request.headers['Authorization'] = 'Bearer $newToken';

                  try {
                    final response = await dio.fetch(request);
                    handler.resolve(response);
                    return;
                  } on DioException catch (retryError) {
                    handler.next(
                      retryError is UserFriendlyDioException
                          ? retryError
                          : UserFriendlyDioException.from(retryError),
                    );
                    return;
                  }
                }
              }
            } catch (refreshError) {
              _refreshFuture = null;
              print('TOKEN REFRESH INTERCEPTOR ERROR: $refreshError');
            }
          }

          handler.next(
            error is UserFriendlyDioException
                ? error
                : UserFriendlyDioException.from(error),
          );
        },
      ),
    );

    _init = true;

    return dio;
  }

  // ============================================================
  // TOKEN REFRESH
  // ============================================================

  Future<bool> _doRefresh() async {
    try {
      final refresh = await _readToken('refresh_token');

      if (refresh == null || refresh.isEmpty) {
        return false;
      }

      // Use a separate Dio instance to avoid interceptor loops.
      final refreshDio = Dio(
        BaseOptions(
          baseUrl: _baseUrl,
          connectTimeout: const Duration(seconds: 20),
          receiveTimeout: const Duration(seconds: 20),
          headers: {
            'Content-Type': 'application/json',
          },
        ),
      );

      final response = await refreshDio.post(
        '/api/auth/refresh',
        data: {
          'refreshToken': refresh,
        },
      );

      final accessToken = response.data['accessToken'] as String?;

      final refreshToken = response.data['refreshToken'] as String?;

      if (accessToken == null ||
          accessToken.isEmpty ||
          refreshToken == null ||
          refreshToken.isEmpty) {
        throw Exception('Invalid token refresh response');
      }

      await setTokens(
        access: accessToken,
        refresh: refreshToken,
      );

      print('TOKEN REFRESH SUCCESSFUL');

      return true;
    } catch (error) {
      if (error is DioException) {
        final status = error.response?.statusCode;
        final responseData = error.response?.data;
        final rawMessage = responseData is Map ? responseData['message'] : null;
        final message =
            rawMessage is List ? rawMessage.join(', ') : rawMessage?.toString();
        print(
          'TOKEN REFRESH FAILED: ${status == null ? error.type.name : 'HTTP $status'}'
          ' ${error.requestOptions.path}${message == null || message.isEmpty ? '' : ' — $message'}',
        );

        // Keep credentials if the server is unreachable or temporarily failing;
        // a later request can retry the refresh with the same refresh token.
        if (status == null || status >= 500) return false;
      } else {
        print('TOKEN REFRESH ERROR: ${error.runtimeType}');
      }

      // A 4xx refresh response means the stored refresh token is no longer valid.
      await _clearTokens();

      return false;
    }
  }

  // ============================================================
  // PUBLIC TOKEN METHODS
  // ============================================================

  Future<String?> getAccessToken() async {
    return _readToken('access_token');
  }

  Future<String?> getRefreshToken() async {
    return _readToken('refresh_token');
  }

  Future<void> setTokens({
    required String access,
    required String refresh,
  }) async {
    await _writeToken('access_token', access);
    await _writeToken('refresh_token', refresh);
  }

  // Clear only authentication tokens.
  Future<void> clear() async {
    await _clearTokens();
  }

  // ============================================================
  // API ERROR HANDLING
  // ============================================================

  static UserFacingNetworkException handleError(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
        return UserFacingNetworkException(
          'Network timeout. Check your connection.',
        );

      case DioExceptionType.connectionError:
        return UserFacingNetworkException(
          'Cannot reach server. Is it running?',
        );

      case DioExceptionType.cancel:
        return const UserFacingNetworkException('Request cancelled.');

      case DioExceptionType.badResponse:
        final code = error.response?.statusCode;

        final rawMessage = error.response?.data is Map
            ? error.response?.data['message']
            : null;
        final message = rawMessage is List
            ? rawMessage.join(', ')
            : rawMessage?.toString() ?? '';

        if (code == 401) {
          final detail = message.isEmpty ? 'Session expired' : message;
          return UserFacingNetworkException(
            '$detail (HTTP 401 at ${error.requestOptions.path}). Please sign in again.',
          );
        }

        if (code == 403) {
          return UserFacingNetworkException(
            message.isNotEmpty
                ? message
                : "You don't have permission to perform this action.",
          );
        }

        if (code == 404) {
          return UserFacingNetworkException(
            message.isNotEmpty ? message : 'API endpoint not found.',
          );
        }

        if (code == 429) {
          return const UserFacingNetworkException(
            'Too many requests. Slow down.',
          );
        }

        if ((code == 502 || code == 503) && message.isNotEmpty) {
          return UserFacingNetworkException(message);
        }

        if (code != null && code >= 500) {
          return const UserFacingNetworkException(
            'Server error. Try again later.',
          );
        }

        return UserFacingNetworkException(
          message.isNotEmpty ? message : 'Request failed ($code)',
        );

      default:
        return const UserFacingNetworkException(
          'Something went wrong. Try again.',
        );
    }
  }
}
