import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/network/dio_client.dart';
import '../models/user_model.dart';

class AuthRepository {
  static Future<void>? _googleSignInInitialization;

  static Future<void> _initializeGoogleSignIn() =>
      _googleSignInInitialization ??= GoogleSignIn.instance.initialize(
        serverClientId: AppConfig.googleClientId,
      );

  static const _storage = FlutterSecureStorage();
  static const _kAccessToken = 'college_access_token';
  static const _kRefreshToken = 'college_refresh_token';
  static const _kUserData = 'college_cached_user';
  static const _kRole = 'college_user_role';
  static String _kWelcomeShown(String role) => 'college_welcome_shown_$role';

  Future<bool> isWelcomeShown(String role) async {
    final v = await _storage.read(key: _kWelcomeShown(role));
    return v == 'true';
  }

  Future<void> markWelcomeShown(String role) async {
    await _storage.write(key: _kWelcomeShown(role), value: 'true');
  }

  Future<void> resetWelcomeShown() async {
    await _storage.delete(key: _kWelcomeShown('COLLEGE_ADMIN'));
    await _storage.delete(key: _kWelcomeShown('COLLEGE_STUDENT'));
    await _storage.delete(key: _kWelcomeShown('STUDENT'));
    await _storage.delete(key: _kWelcomeShown('COLLEGE_FACULTY'));
    await _storage.delete(key: _kWelcomeShown('TEACHER'));
    await _storage.delete(key: _kWelcomeShown('PARENT'));
  }

  // ═══════════════════════════════════════════════════════════
  // LOGIN
  // 1. POST /auth/login → tokens + basic user
  // 2. GET  /auth/me     → full profile (name, school.name, avatar)
  // 3. Persist tokens + user cache
  // ═══════════════════════════════════════════════════════════
  Future<UserModel> login({
    required String email,
    required String password,
    required String role,
  }) async {
    print('[AUTH] login start');
    try {
      final res = await DioClient.instance.client.post(
        '/auth/login',
        data: {
          'email': email,
          'password': password,
          'role': role,
        },
      );

      final data = res.data as Map<String, dynamic>;
      final access = data['accessToken'] as String?;
      final refresh = data['refreshToken'] as String?;
      if (access == null || refresh == null) {
        throw Exception('Invalid login response from server');
      }

      // Save tokens FIRST so the next call (/auth/me) is authenticated
      await DioClient.instance.setTokens(access: access, refresh: refresh);
      await _storage.write(key: _kRole, value: role);

      // Fetch full profile — includes name, school.name, avatarUrl
      final meRes = await DioClient.instance.client.get('/auth/me');
      final user = UserModel.fromJson(meRes.data as Map<String, dynamic>);

      // Cache for offline restore
      await _storage.write(key: _kUserData, value: jsonEncode(user.toJson()));

      print('[AUTH] login success');
      return user;

    } on DioException catch (e) {
      print('[AUTH] login failed: ${DioClient.describe(e)}');
      throw Exception(DioClient.friendly(e));
    } catch (e) {
      print('[AUTH] login unexpected error: $e');
      throw Exception('Network error. Check your connection.');
    }
  }

  // ═══════════════════════════════════════════════════════════
  // GOOGLE SIGN-IN
  // 1. google_sign_in → Google ID token
  // 2. POST /auth/google → our tokens + basic user
  // 3. GET  /auth/me     → full profile
  // ═══════════════════════════════════════════════════════════
  // GOOGLE SIGN-IN
  // Web uses the GIS `renderButton` flow (see GoogleSignInButton) which
  // yields an ID token via `onCurrentUserChanged`; Android uses `signIn`.
  // Both finish with `completeGoogleLogin(idToken)`.
  // ═══════════════════════════════════════════════════════════

  /// Android/iOS: obtain an ID token via `signIn`, then exchange it.
  Future<UserModel> googleLogin() async {
    if (!AppConfig.isGoogleConfigured) {
      throw Exception(
        'Google sign-in is not configured. Build with '
        '--dart-define=GOOGLE_CLIENT_ID=<your-web-client-id>.',
      );
    }
    String idToken;
    try {
      await _initializeGoogleSignIn();
      // Clear a previously selected account before opening the account picker.
      await GoogleSignIn.instance.signOut();
      final account = await GoogleSignIn.instance.authenticate();
      final auth = account.authentication;
      final token = auth.idToken;
      if (token == null || token.isEmpty) {
        throw Exception('Could not obtain a Google ID token. Please try again.');
      }
      idToken = token;
    } on PlatformException catch (e) {
      throw Exception(_friendlyGoogleError(e));
    } finally {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
    }
    return completeGoogleLogin(idToken);
  }

  /// Exchange a Google ID token with our backend and persist the session.
  Future<UserModel> completeGoogleLogin(String idToken) async {
    try {
      final res = await DioClient.instance.client.post(
        '/auth/google',
        data: {'idToken': idToken},
      );
      final data = res.data as Map<String, dynamic>;
      final access = data['accessToken'] as String?;
      final refresh = data['refreshToken'] as String?;
      if (access == null || refresh == null) {
        throw Exception('Invalid Google login response from server');
      }

      await DioClient.instance.setTokens(access: access, refresh: refresh);
      await _storage.write(key: _kRole, value: 'PUBLIC');

      final meRes = await DioClient.instance.client.get('/auth/me');
      final user = UserModel.fromJson(meRes.data as Map<String, dynamic>);
      await _storage.write(key: _kUserData, value: jsonEncode(user.toJson()));
      return user;
    } on DioException catch (e) {
      throw Exception(_errorMessage(e));
    }
  }

  /// Map low-level Google Sign-In errors to a short, user-safe message.
  /// Never surface a raw server error (e.g. a 403 PERMISSION_DENIED).
  String _friendlyGoogleError(PlatformException e) {
    switch (e.code) {
      case 'sign_in_canceled':
      case 'canceled':
        return 'Google sign-in cancelled';
      case 'interrupted':
        return 'Google sign-in was interrupted. Please try again.';
      case 'network_error':
        return 'Network error during Google sign-in. Check your connection.';
      case 'sign_in_failed':
      case 'unknown_error':
      default:
        // A 403 (e.g. People API disabled) surfaces here as a generic failure.
        return 'Google sign-in failed. Please try again. If this persists, '
            'enable the Google People API in Google Cloud Console.';
    }
  }

  // ═══════════════════════════════════════════════════════════
  // SESSION RESTORE
  // ═══════════════════════════════════════════════════════════
  Future<UserModel?> getCurrentUser() async {
    try {
      final res = await DioClient.instance.client.get('/auth/me');
      final user = UserModel.fromJson(res.data as Map<String, dynamic>);
      await _storage.write(key: _kUserData, value: jsonEncode(user.toJson()));
      return user;
    } on DioException catch (e) {
      print('[AUTH] session check failed: ${DioClient.describe(e)}');
      if (e.response?.statusCode == 401) {
        await clearSession();
        return null;
      }
      // Network error → try cached user
      final cached = await _loadCachedUser();
      if (cached != null) return cached;
      throw Exception(_errorMessage(e));
    }
  }

  Future<bool> hasSession() async {
    final token = await _storage.read(key: _kAccessToken);
    return token != null && token.isNotEmpty;
  }

  // ═══════════════════════════════════════════════════════════
  // LOGOUT
  // ═══════════════════════════════════════════════════════════
  Future<void> logout() async {
    try {
      final refresh = await _storage.read(key: _kRefreshToken);
      if (refresh != null) {
        await DioClient.instance.client.post(
          '/auth/logout',
          data: {'refreshToken': refresh},
        );
      }
    } catch (_) {
      // Ignore network errors on logout
    }
    await clearSession();
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      await DioClient.instance.client.post(
        '/auth/change-password',
        data: {
          'currentPassword': currentPassword,
          'newPassword': newPassword,
        },
      );
    } on DioException catch (e) {
      throw Exception(DioClient.friendly(e));
    } catch (e) {
      throw Exception('Network error. Check your connection.');
    }
  }

  Future<void> clearSession() async {
    await DioClient.instance.clear();
    await _storage.delete(key: _kAccessToken);
    await _storage.delete(key: _kRefreshToken);
    await _storage.delete(key: _kUserData);
    await _storage.delete(key: _kRole);
  }

  Future<String?> getSavedRole() => _storage.read(key: _kRole);

  // ═══════════════════════════════════════════════════════════
  // INTERNAL HELPERS
  // ═══════════════════════════════════════════════════════════
  Future<UserModel?> _loadCachedUser() async {
    final raw = await _storage.read(key: _kUserData);
    if (raw == null || raw.isEmpty) return null;
    try {
      return UserModel.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  String _errorMessage(DioException e) {
    final status = e.response?.statusCode;
    final data = e.response?.data;
    String? serverMsg;
    if (data is Map && data['message'] != null) {
      final m = data['message'];
      serverMsg = m is List ? m.join(', ') : m.toString();
    }
    final friendly = DioClient.friendly(e);
    if (status == 401) return serverMsg ?? 'Invalid credentials';
    if (status == 400) return serverMsg ?? 'Invalid request';
    if (e.type == DioExceptionType.badResponse && serverMsg != null) {
      return serverMsg;
    }
    return friendly;
  }
}
