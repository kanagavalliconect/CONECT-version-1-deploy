
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/data/models/user_model.dart';
import '../../features/auth/presentation/providers/auth_provider.dart';
import 'theme_state.dart';
import 'app_colors.dart';

class ThemeNotifier extends StateNotifier<AppThemeState> {
  String? _loadedSchoolId;
  Object? _loadedThemeVersion;

  ThemeNotifier() : super(AppThemeState.defaultTheme());

  /// Applies the theme belonging to the currently authenticated user.
  ///
  /// Every authentication update is evaluated again. This ensures that
  /// a changed theme for the SAME institution is also applied.
  void applyFromUser(UserModel? user) {
    // Logged-out users always receive the default theme.
    if (user == null) {
      reset();
      return;
    }

    final role = user.role.toUpperCase();

    // Super Admin, Public and Guest users use the default Conect theme.
    if (role == 'SUPER_ADMIN' ||
        role == 'PUBLIC' ||
        role == 'GUEST') {
      _loadedSchoolId = null;
      _loadedThemeVersion = null;
      state = AppThemeState.defaultTheme();
      AppColors.setTheme(state);
      return;
    }

    // Track the currently authenticated institution and theme version.
    _loadedSchoolId = user.schoolId;
    _loadedThemeVersion = user.themeVersion;

    // No assigned institution theme: use the default theme.
    if (user.theme == null) {
      state = AppThemeState.defaultTheme();
      AppColors.setTheme(state);
      return;
    }

    // Apply the institution's assigned theme.
    state = AppThemeState.fromJson(user.theme!);
    AppColors.setTheme(state);
  }

  /// Updates the currently active theme.
  ///
  /// Use this after successfully saving or refreshing a theme.
  void updateTheme(AppThemeState newTheme) {
    state = newTheme;
    AppColors.setTheme(newTheme);
  }

  /// Resets the theme and institution tracking.
  void reset() {
    _loadedSchoolId = null;
    _loadedThemeVersion = null;
    state = AppThemeState.defaultTheme();
    AppColors.setTheme(state);
  }

  String? get loadedSchoolId => _loadedSchoolId;

  Object? get loadedThemeVersion => _loadedThemeVersion;
}

final themeProvider =
    StateNotifierProvider<ThemeNotifier, AppThemeState>((ref) {
  final notifier = ThemeNotifier();

  // Listen for authentication changes.
  ref.listen<UserModel?>(
    authProvider.select((authState) => authState.user),
    (previousUser, nextUser) {
      final previousSchoolId = previousUser?.schoolId;
      final nextSchoolId = nextUser?.schoolId;

      final previousThemeVersion = previousUser?.themeVersion;
      final nextThemeVersion = nextUser?.themeVersion;

      final institutionChanged =
          previousSchoolId != nextSchoolId;

      final themeVersionChanged =
          previousThemeVersion != nextThemeVersion;

      final userChanged =
          previousUser != nextUser;

      if (institutionChanged ||
          themeVersionChanged ||
          userChanged) {
        notifier.applyFromUser(nextUser);
      }
    },
    fireImmediately: true,
  );

  return notifier;
});
