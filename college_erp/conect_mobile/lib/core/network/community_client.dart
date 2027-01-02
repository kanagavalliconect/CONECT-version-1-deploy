import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart'
    show debugPrint, kDebugMode;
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
              if (retryError.requestOptions.extra['skipCollegeFallback'] == true) {
                return handler.next(retryError);
              }
              final fallback = await _collegeFallback(retryError.requestOptions);
              if (fallback != null) return handler.resolve(fallback);
              return handler.next(retryError);
            }
          }
        }
        if (error.requestOptions.extra['skipCollegeFallback'] == true) {
          return handler.next(error);
        }
        final fallback = await _collegeFallback(error.requestOptions);
        if (fallback != null) return handler.resolve(fallback);
        handler.next(error);
      },
    ));

  Dio get client => dio;

  Future<Response<dynamic>?> _collegeFallback(RequestOptions request) async {
    final method = request.method.toUpperCase();
    final path = _collegeFallbackPath(request.path, method);
    if (path == null) return null;

    try {
      final response = await DioClient.instance.client.request<dynamic>(
        path,
        queryParameters: request.queryParameters,
        data: request.data,
        options: Options(method: request.method),
      );
      if (kDebugMode) {
        debugPrint('[Community API] College fallback served ${request.path}');
      }
      return response;
    } on DioException catch (error) {
      if (kDebugMode) {
        debugPrint(
          '[Community API] College fallback failed for ${request.path}: '
          '${error.response?.statusCode ?? error.type.name}',
        );
      }
      return null;
    }
  }

  String? _collegeFallbackPath(String requestPath, String method) {
    if (method == 'GET') {
      if (requestPath == '/community/feed') return '/feed';
      if (requestPath == '/community/careers') return '/careers';
      if (requestPath == '/community/events') return '/events';
      if (requestPath == '/community/games/leaderboard') {
        return '/games/leaderboard';
      }
      if (requestPath == '/community/games/daily-leaderboard') {
        return '/games/daily-leaderboard';
      }
      final event = RegExp(
        r'^/community/events/COLLEGE/([^/]+)(?:/(attendees|registrations))?$',
      ).firstMatch(requestPath);
      if (event != null) {
        final suffix = event.group(2) == null ? '' : '/attendees';
        return '/events/${event.group(1)}$suffix';
      }
      final career = RegExp(r'^/community/careers/COLLEGE/([^/]+)$')
          .firstMatch(requestPath);
      if (career != null) return '/careers/${career.group(1)}';
      return null;
    }

    if (method == 'POST') {
      final eventRsvp =
          RegExp(r'^/community/events/COLLEGE/([^/]+)/rsvp$')
              .firstMatch(requestPath);
      if (eventRsvp != null) return '/events/${eventRsvp.group(1)}/rsvp';
      final careerAction = RegExp(
        r'^/community/careers/COLLEGE/([^/]+)/(save|apply)$',
      ).firstMatch(requestPath);
      if (careerAction != null) {
        return '/careers/${careerAction.group(1)}/${careerAction.group(2)}';
      }
    }
    return null;
  }

  static String get origin => _baseUrl.replaceFirst(RegExp(r'/api$'), '');

  static String get _baseUrl {
    const configured = String.fromEnvironment('COMMUNITY_API_BASE_URL');
    if (configured.isNotEmpty) return configured;
    // The College API defaults to the production service too. Use its paired
    // School community API in debug builds so both services verify the same
    // College JWT. Local full-stack development can override this explicitly.
    return 'https://conect-version-1-deploy-production.up.railway.app/api';
  }
}
