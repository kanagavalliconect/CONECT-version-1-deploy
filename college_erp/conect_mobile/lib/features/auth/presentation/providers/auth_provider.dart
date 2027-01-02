import 'package:flutter_riverpod/flutter_riverpod.dart';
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

  // ✅ ADD THIS METHOD
  bool hasModule(String key) {
    if (user == null) return false;
    // Super Admin has access to everything
    if (user!.role == 'SUPER_ADMIN') return true;
// (COLLEGE_ADMIN does NOT bypass — modules still apply)
    // Otherwise check the modules list
    return user!.modules.contains(key) || user!.modules.contains('*');
  }
}

 



class AuthNotifier extends StateNotifier<AuthState> {
  final AuthRepository _repo;
  AuthNotifier(this._repo) : super(AuthState()) {
    // 👇 Run bootstrap immediately — fixes the infinite spinner bug
    restoreSession();
  }

  Future<bool> login({
    required String email,
    required String password,
    required String role,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final user =
          await _repo.login(email: email, password: password, role: role);
      state = state.copyWith(
        user: user,
        isLoading: false,
        isBootstrapping: false,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        isBootstrapping: false,
        error: e.toString(),
      );
      return false;
    }
  }

  Future<bool> googleLogin() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final user = await _repo.googleLogin();
      state = state.copyWith(
        user: user,
        isLoading: false,
        isBootstrapping: false,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        isBootstrapping: false,
        error: e.toString(),
      );
      return false;
    }
  }

  /// Web (GIS renderButton) path: complete login from an ID token.
  Future<bool> googleLoginWithToken(String idToken) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final user = await _repo.completeGoogleLogin(idToken);
      state = state.copyWith(
        user: user,
        isLoading: false,
        isBootstrapping: false,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        isBootstrapping: false,
        error: e.toString(),
      );
      return false;
    }
  }

  Future<void> restoreSession() async {
    try {
      final hasSession = await _repo.hasSession();
      if (!hasSession) {
        state = state.copyWith(
          clearUser: true,
          isBootstrapping: false,
        );
        return;
      }
      final user = await _repo.getCurrentUser();
      state = state.copyWith(
        user: user,
        isBootstrapping: false,
      );
    } catch (_) {
      state = state.copyWith(
        clearUser: true,
        isBootstrapping: false,
      );
    }
  }

  Future<void> logout() async {
    ChatSocket.disconnect();
    await _repo.logout();
    state = AuthState(isBootstrapping: false);
  }

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _repo.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      state = state.copyWith(isLoading: false);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      return false;
    }
  }

  /// Re-fetch /auth/me so `modules` reflects newly enabled/disabled modules.
  Future<void> refreshProfile() async {
    try {
      final user = await _repo.getCurrentUser();
      state = state.copyWith(user: user, isBootstrapping: false);
    } catch (_) {
      // keep existing user on failure
    }
  }

  void clearError() => state = state.copyWith(clearError: true);
}

final authProvider =
    StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(ref.watch(authRepositoryProvider));
});