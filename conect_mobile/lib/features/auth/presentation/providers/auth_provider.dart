
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';

import '../../data/models/user_model.dart';
import '../../data/repositories/auth_repository.dart';
import '../../../chat/data/chat_socket.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository();
});

class AuthState {
  final UserModel? user;
  final bool isLoading;
  final bool isBootstrapping;
  final String? error;

  AuthState({
    this.user,
    this.isLoading = false,
    this.isBootstrapping = true,
    this.error,
  });

  AuthState copyWith({
    UserModel? user,
    bool? isLoading,
    bool? isBootstrapping,
    String? error,
    bool clearError = false,
    bool clearUser = false,
  }) {
    return AuthState(
      user: clearUser ? null : (user ?? this.user),
      isLoading: isLoading ?? this.isLoading,
      isBootstrapping: isBootstrapping ?? this.isBootstrapping,
      error: clearError ? null : (error ?? this.error),
    );
  }

  /// Checks whether the authenticated user can access a module.
  bool hasModule(String key) {
    final currentUser = user;

    if (currentUser == null) return false;

    // Super Admin has access to all modules.
    if (currentUser.role == 'SUPER_ADMIN') return true;

    // Enabled modules are granted; explicit disabled entries take priority.
    final normalizedKey = key.toLowerCase();
    final disabled = currentUser.disabledModules
        .map((module) => module.toLowerCase())
        .contains(normalizedKey);
    if (disabled) return false;

    return currentUser.modules
            .map((module) => module.toLowerCase())
            .contains(normalizedKey) ||
        currentUser.modules.contains('*');
  }

  bool get isAuthenticated => user != null;

  String get normalizedRole => user?.role.toUpperCase() ?? '';

  bool get isSuperAdmin => normalizedRole == 'SUPER_ADMIN';

  bool get isInstitutionAdmin =>
      normalizedRole == 'ADMIN' || normalizedRole == 'COLLEGE_ADMIN';

  bool get isTeacher =>
      normalizedRole == 'TEACHER' || normalizedRole == 'COLLEGE_FACULTY';

  bool get isStudent =>
      normalizedRole == 'STUDENT' || normalizedRole == 'COLLEGE_STUDENT';

  bool get isParent => normalizedRole == 'PARENT';

  bool get isPublic => normalizedRole == 'PUBLIC' || normalizedRole == 'GUEST';
}

class AuthNotifier extends StateNotifier<AuthState> {
  final AuthRepository _repo;

  AuthNotifier(this._repo) : super(AuthState()) {
    restoreSession();
  }

  // --------------------------------------------------
  // GOOGLE PUBLIC LOGIN
  // --------------------------------------------------

  Future<bool> loginWithGoogle() async {
    state = state.copyWith(
      isLoading: true,
      clearError: true,
    );

    try {
      debugPrint('GOOGLE LOGIN: Starting');

      final user = await _repo.loginWithGoogle();

      debugPrint('GOOGLE LOGIN: Backend returned user');
      debugPrint('GOOGLE LOGIN: Role = ${user.role}');

      // Google authentication is restricted to PUBLIC users.
      if (user.role != 'PUBLIC') {
        await _repo.clearSession();

        throw Exception(
          'Google sign-in is available only for Public accounts.',
        );
      }

      state = state.copyWith(
        user: user,
        isLoading: false,
        isBootstrapping: false,
        clearError: true,
      );

      debugPrint('GOOGLE LOGIN: SUCCESS');

      return true;
    } catch (e, stackTrace) {
      debugPrint('========== GOOGLE LOGIN FAILED ==========');
      debugPrint('ERROR: $e');
      debugPrint('STACK TRACE: $stackTrace');

      final cleanError = e.toString().replaceFirst(
            'Exception: ',
            '',
          );

      state = state.copyWith(
        isLoading: false,
        isBootstrapping: false,
        error: cleanError,
      );

      return false;
    }
  }

  // --------------------------------------------------
  // NORMAL LOGIN
  // --------------------------------------------------

  Future<bool> login({
    required String email,
    required String password,
    required String role,
  }) async {
    state = state.copyWith(
      isLoading: true,
      clearError: true,
    );

    try {
      final user = await _repo.login(
        email: email,
        password: password,
        role: role,
      );

      // Updating AuthState triggers Riverpod listeners,
      // including themeTokensProvider.
      state = state.copyWith(
        user: user,
        isLoading: false,
        isBootstrapping: false,
        clearError: true,
      );

      return true;
    } catch (e) {
      final cleanError = e.toString().replaceAll(
            'Exception: ',
            '',
          );

      state = state.copyWith(
        isLoading: false,
        isBootstrapping: false,
        error: cleanError,
      );

      return false;
    }
  }

  // --------------------------------------------------
  // REFRESH AUTHENTICATED USER
  // --------------------------------------------------

  /// Fetches the latest authenticated user from the backend.
  ///
  /// Call this after Super Admin updates an institution's
  /// theme or module assignments.
  ///
  /// Updating AuthState notifies Riverpod consumers and allows
  /// themeTokensProvider to rebuild using the latest user data.
  Future<void> refreshUser() async {
    try {
      final user = await _repo.getCurrentUser();

      if (user != null) {
        state = state.copyWith(
          user: user,
          clearError: true,
        );

        debugPrint('AUTH: User refreshed successfully');
        debugPrint('AUTH: Role = ${user.role}');
      }
    } catch (e, stackTrace) {
      debugPrint('AUTH: User refresh failed: $e');
      debugPrint('$stackTrace');
    }
  }

  // --------------------------------------------------
  // RESTORE SESSION
  // --------------------------------------------------

  /// Restores the existing authenticated session on app startup.
  ///
  /// The restored user is assigned to AuthState so the existing
  /// theme provider can load the correct institution theme.
  Future<void> restoreSession() async {
    try {
      final hasSession = await _repo.hasSession();

      if (!hasSession) {
        state = state.copyWith(
          clearUser: true,
          isLoading: false,
          isBootstrapping: false,
          clearError: true,
        );

        return;
      }

      final user = await _repo.getCurrentUser();

      state = state.copyWith(
        user: user,
        isLoading: false,
        isBootstrapping: false,
        clearError: true,
        clearUser: user == null,
      );

      debugPrint('AUTH: Session restored');
      debugPrint('AUTH: Role = ${user?.role}');
    } catch (e, stackTrace) {
      debugPrint('AUTH: Session restoration failed: $e');
      debugPrint('$stackTrace');

      state = state.copyWith(
        clearUser: true,
        isLoading: false,
        isBootstrapping: false,
        clearError: true,
      );
    }
  }

  // --------------------------------------------------
  // LOGOUT
  // --------------------------------------------------

  Future<void> logout() async {
    debugPrint('AUTH: Logout started');

    // 1. Disconnect the active chat socket.
    try {
      ChatSocket.disconnect();
    } catch (e) {
      debugPrint('AUTH: Chat socket disconnect error: $e');
    }

    // 2. Clear authentication state immediately.
    // This notifies Riverpod listeners and allows the router
    // to redirect the user to the login screen immediately.
    state = AuthState(
      user: null,
      isLoading: false,
      isBootstrapping: false,
      error: null,
    );

    debugPrint('AUTH: Local authentication state cleared');

    // 3. Perform repository cleanup in the background.
    // Do not wait for API logout, Firebase, Google sign-out,
    // or secure-storage cleanup before allowing navigation.
    unawaited(
      _performLogoutCleanup(),
    );
  }

  /// Performs remaining logout operations without blocking navigation.
  Future<void> _performLogoutCleanup() async {
    try {
      await _repo.logout();

      debugPrint('AUTH: Logout cleanup completed');
    } catch (e, stackTrace) {
      debugPrint('AUTH: Background logout cleanup failed: $e');
      debugPrint('$stackTrace');
    }
  }

  // --------------------------------------------------
  // ERROR HANDLING
  // --------------------------------------------------

  void clearError() {
    state = state.copyWith(clearError: true);
  }
}

// --------------------------------------------------
// AUTH PROVIDER
// --------------------------------------------------

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>(
  (ref) {
    return AuthNotifier(
      ref.watch(authRepositoryProvider),
    );
  },
);
