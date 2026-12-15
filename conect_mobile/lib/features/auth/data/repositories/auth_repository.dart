
import 'dart:convert';

import 'package:dio/dio.dart';
import '../../../notifications/data/services/push_notification_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/network/dio_client.dart';
import '../models/user_model.dart';

class AuthRepository {
  // OAuth Web client from android/app/google-services.json (client_type: 3).
  // Passing this explicitly ensures Google Sign-In returns an ID token that
  // Firebase Authentication and the Conect API can validate in APK builds.
  static const String _googleServerClientId =
      '676856714935-rc38cil4gs6uj3kao3tf332g8o24sa2p.apps.googleusercontent.com';
  static const _storage = FlutterSecureStorage();
  static Future<void>? _googleSignInInitialization;

  static const _kAccessToken = 'access_token';
  static const _kRefreshToken = 'refresh_token';
  static const _kUserData = 'cached_user';
  static const _kRole = 'user_role';

  // ============================================================
  // NORMAL EMAIL / PASSWORD LOGIN
  // ============================================================

  Future<UserModel> login({
    required String email,
    required String password,
    required String role,
  }) async {
    try {
      final res = await DioClient.instance.client.post(
        '/auth/login',
        data: {
          'email': email.trim().toLowerCase(),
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

      await DioClient.instance.setTokens(
        access: access,
        refresh: refresh,
      );

      await _writeLocal(_kRole, role);

      final userJson = data['user'] as Map<String, dynamic>?;

      if (userJson == null) {
        throw Exception('Login response missing user data');
      }

      final user = UserModel.fromJson(userJson);

      await _writeLocal(
        _kUserData,
        jsonEncode(user.toJson()),
      );

      return user;
    } on DioException catch (e) {
      throw Exception(_errorMessage(e));
    }
  }

  // ============================================================
  // LOCAL STORAGE HELPERS
  // ============================================================

  Future<String?> _readLocal(String key) async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(key);
    }

    return _storage.read(key: key);
  }

  Future<void> _writeLocal(String key, String value) async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, value);
    } else {
      await _storage.write(key: key, value: value);
    }
  }

  Future<void> _deleteLocal(String key) async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(key);
    } else {
      await _storage.delete(key: key);
    }
  }

  // ============================================================
  // GOOGLE SIGN-IN INITIALIZATION
  // ============================================================

  Future<void> _ensureGoogleSignInInitialized() async {
    final initialization = _googleSignInInitialization ??=
        GoogleSignIn.instance.initialize(
          serverClientId: _googleServerClientId,
        );

    try {
      await initialization;
    } catch (_) {
      _googleSignInInitialization = null;
      rethrow;
    }
  }

  // ============================================================
  // GOOGLE LOGIN
  // ============================================================

  Future<UserModel> loginWithGoogle() async {
    try {
      debugPrint('========== GOOGLE LOGIN STARTED ==========');
      debugPrint('Platform: ${kIsWeb ? "WEB" : "MOBILE"}');

      String? idToken;

      // --------------------------------------------------------
      // GOOGLE LOGIN FOR FLUTTER WEB
      // --------------------------------------------------------

      if (kIsWeb) {
        debugPrint('Starting Firebase Google popup...');

        final googleProvider = GoogleAuthProvider();

        googleProvider.addScope('email');
        googleProvider.addScope('profile');
        googleProvider.setCustomParameters({'prompt': 'select_account'});

        // Clear any Firebase session so Google presents the account chooser.
        await FirebaseAuth.instance.signOut();

        final credential = await FirebaseAuth.instance
            .signInWithPopup(googleProvider);

        debugPrint('Google popup completed successfully');

        final firebaseUser = credential.user;

        if (firebaseUser == null) {
          throw Exception(
            'Google authentication returned no user',
          );
        }

        debugPrint('Firebase user: ${firebaseUser.email}');
        debugPrint('Firebase UID: ${firebaseUser.uid}');

        idToken = await firebaseUser.getIdToken(true);

        debugPrint(
          'Firebase ID token received: ${idToken != null}',
        );
      }

      // --------------------------------------------------------
      // GOOGLE LOGIN FOR ANDROID / IOS
      // --------------------------------------------------------

      else {
        debugPrint('Initializing Google Sign-In...');

        await _ensureGoogleSignInInitialized();

        // Force the native account picker instead of reusing a prior account.
        await GoogleSignIn.instance.signOut();
        await FirebaseAuth.instance.signOut();

        debugPrint('Opening Google account selector...');

        final googleUser =
            await GoogleSignIn.instance.authenticate();

        debugPrint(
          'Google account selected: ${googleUser.email}',
        );

        final googleAuth = googleUser.authentication;

        final googleIdToken = googleAuth.idToken;

        if (googleIdToken == null || googleIdToken.isEmpty) {
          throw Exception('Google ID token is missing');
        }

        final firebaseCredential =
            GoogleAuthProvider.credential(
          idToken: googleIdToken,
        );

        debugPrint('Authenticating with Firebase...');

        final userCredential =
            await FirebaseAuth.instance.signInWithCredential(
          firebaseCredential,
        );

        final firebaseUser = userCredential.user;

        if (firebaseUser == null) {
          throw Exception(
            'Firebase authentication returned no user',
          );
        }

        idToken = await firebaseUser.getIdToken(true);

        debugPrint('Firebase authentication successful');
      }

      // --------------------------------------------------------
      // VALIDATE FIREBASE TOKEN
      // --------------------------------------------------------

      if (idToken == null || idToken.isEmpty) {
        throw Exception(
          'Could not retrieve Firebase authentication token',
        );
      }

      debugPrint('Firebase token available');
      debugPrint('Sending token to Conect backend...');

      // --------------------------------------------------------
      // SEND TOKEN TO NESTJS BACKEND
      // --------------------------------------------------------

      final response = await DioClient.instance.client.post(
        '/auth/google',
        data: {
          'idToken': idToken,
        },
      );

      debugPrint(
        'Backend Google login response: ${response.statusCode}',
      );

      final data = response.data as Map<String, dynamic>;

      final accessToken = data['accessToken'] as String?;
      final refreshToken = data['refreshToken'] as String?;
      final userJson = data['user'] as Map<String, dynamic>?;

      if (accessToken == null ||
          refreshToken == null ||
          userJson == null) {
        throw Exception(
          'Invalid Google login response from server',
        );
      }

      // --------------------------------------------------------
      // SAVE CONECT SESSION
      // --------------------------------------------------------

      await DioClient.instance.setTokens(
        access: accessToken,
        refresh: refreshToken,
      );

      final user = UserModel.fromJson(userJson);

      await _writeLocal(_kRole, user.role);

      await _writeLocal(
        _kUserData,
        jsonEncode(user.toJson()),
      );

      debugPrint('Google login completed successfully');
      debugPrint('Logged in user: ${user.email}');
      debugPrint('User role: ${user.role}');
      debugPrint('==========================================');

      return user;
    }

    // ----------------------------------------------------------
    // FIREBASE AUTHENTICATION ERRORS
    // ----------------------------------------------------------

    on FirebaseAuthException catch (e, stackTrace) {
      debugPrint('FIREBASE GOOGLE LOGIN FAILED');
      debugPrint('Code: ${e.code}');
      debugPrint('Message: ${e.message}');
      debugPrint('Plugin: ${e.plugin}');
      debugPrint('Stack: $stackTrace');

      rethrow;
    }

    // ----------------------------------------------------------
    // BACKEND API ERRORS
    // ----------------------------------------------------------

    on DioException catch (e, stackTrace) {
      debugPrint('BACKEND GOOGLE LOGIN FAILED');
      debugPrint('Status: ${e.response?.statusCode}');
      debugPrint('Response: ${e.response?.data}');
      debugPrint('Request URL: ${e.requestOptions.uri}');
      debugPrint('Request method: ${e.requestOptions.method}');
      debugPrint('Stack: $stackTrace');

      throw Exception(_errorMessage(e));
    }

    // ----------------------------------------------------------
    // OTHER ERRORS
    // ----------------------------------------------------------

    catch (e, stackTrace) {
      debugPrint('GOOGLE LOGIN FAILED');
      debugPrint('Error type: ${e.runtimeType}');
      debugPrint('Error: $e');
      debugPrint('Stack: $stackTrace');

      rethrow;
    }
  }

  // ============================================================
  // GET CURRENT USER
  // ============================================================

  Future<UserModel?> getCurrentUser() async {
    try {
      final res = await DioClient.instance.client.get('/auth/me');

      final user = UserModel.fromJson(
        res.data as Map<String, dynamic>,
      );

      await _writeLocal(
        _kUserData,
        jsonEncode(user.toJson()),
      );

      return user;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await clearSession();
        return null;
      }

      final cached = await _loadCachedUser();

      if (cached != null) {
        return cached;
      }

      throw Exception(_errorMessage(e));
    }
  }

  // ============================================================
  // SESSION MANAGEMENT
  // ============================================================

  Future<bool> hasSession() async {
    final token = await _readLocal(_kAccessToken);

    return token != null && token.isNotEmpty;
  }

  // ============================================================
  // FAST LOGOUT
  // ============================================================

  Future<void> logout() async {
    debugPrint('AUTH REPOSITORY: Logout started');

    // Remove the signed-in device token before clearing the access token.
    await PushNotificationService.instance.unregister();

    // Capture the refresh token before deleting local credentials.
    String? refreshToken;
    String? accessToken;

    try {
      refreshToken = await _readLocal(_kRefreshToken);
      accessToken = await _readLocal(_kAccessToken);
    } catch (e) {
      debugPrint('Could not read logout tokens: $e');
    }

    // Clear the local session immediately.
    try {
      await clearSession();
      debugPrint('AUTH REPOSITORY: Local session cleared');
    } catch (e) {
      debugPrint('Local session cleanup error: $e');
    }

    // Do not wait for server or external account sign-out.
    if (refreshToken != null && refreshToken.isNotEmpty) {
      _revokeServerSession(
        refreshToken: refreshToken,
        accessToken: accessToken,
      );
    }

    _signOutExternalAccounts();

    debugPrint('AUTH REPOSITORY: Logout completed locally');
  }

  // ============================================================
  // BACKGROUND SERVER LOGOUT
  // ============================================================

  Future<void> _revokeServerSession({
    required String refreshToken,
    String? accessToken,
  }) async {
    try {
      await DioClient.instance.client
          .post(
            '/auth/logout',
            data: {
              'refreshToken': refreshToken,
            },
            options: Options(
              // Skip the normal auth interceptor.
              // Prevents an old token from being attached.
              extra: {
                'skipAuth': true,
              },
              headers: {
                if (accessToken != null && accessToken.isNotEmpty)
                  'Authorization': 'Bearer $accessToken',
              },
              receiveTimeout: const Duration(seconds: 3),
              sendTimeout: const Duration(seconds: 3),
              connectTimeout: const Duration(seconds: 3),
            ),
          )
          .timeout(const Duration(seconds: 3));

      debugPrint('BACKGROUND LOGOUT: Server session revoked');
    } catch (e) {
      debugPrint('BACKGROUND LOGOUT: Server logout failed: $e');
    }
  }

  // ============================================================
  // BACKGROUND FIREBASE / GOOGLE SIGN-OUT
  // ============================================================

  void _signOutExternalAccounts() {
    Future<void>(() async {
      try {
        await FirebaseAuth.instance.signOut();

        debugPrint('FIREBASE: Signed out');

        if (!kIsWeb) {
          await _ensureGoogleSignInInitialized();

          await GoogleSignIn.instance.signOut();

          debugPrint('GOOGLE: Signed out');
        }
      } catch (e) {
        debugPrint('External account sign-out error: $e');
      }
    });
  }

  // ============================================================
  // CLEAR LOCAL SESSION
  // ============================================================

  Future<void> clearSession() async {
    // Remove access and refresh tokens.
    await DioClient.instance.clear();

    // Remove cached user and role.
    await _deleteLocal(_kAccessToken);
    await _deleteLocal(_kRefreshToken);
    await _deleteLocal(_kUserData);
    await _deleteLocal(_kRole);
  }

  // ============================================================
  // SAVED ROLE
  // ============================================================

  Future<String?> getSavedRole() {
    return _readLocal(_kRole);
  }

  // ============================================================
  // LOAD CACHED USER
  // ============================================================

  Future<UserModel?> _loadCachedUser() async {
    final raw = await _readLocal(_kUserData);

    if (raw == null || raw.isEmpty) {
      return null;
    }

    try {
      return UserModel.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (e) {
      debugPrint('Cached user parsing error: $e');
      return null;
    }
  }

  // ============================================================
  // API ERROR HANDLING
  // ============================================================

  String _errorMessage(DioException e) {
    final status = e.response?.statusCode;
    final data = e.response?.data;

    String? serverMsg;

    if (data is Map && data['message'] != null) {
      final message = data['message'];

      serverMsg = message is List
          ? message.join(', ')
          : message.toString();
    }

    debugPrint('API ERROR STATUS: $status');
    debugPrint('API ERROR RESPONSE: $data');
    debugPrint('API ERROR PATH: ${e.requestOptions.path}');

    if (status == 401) {
      return serverMsg ?? 'Invalid credentials';
    }

    if (status == 400) {
      return serverMsg ?? 'Invalid request';
    }

    if (status == 403) {
      return serverMsg ?? 'Access forbidden';
    }

    if (status == 404) {
      return serverMsg ?? 'Google login API endpoint not found';
    }

    if (status == 500) {
      return serverMsg ?? 'Server error. Check backend logs.';
    }

    if (e.type == DioExceptionType.connectionError) {
      return 'Cannot reach server. Check your connection.';
    }

    return serverMsg ?? 'Network error';
  }
}
