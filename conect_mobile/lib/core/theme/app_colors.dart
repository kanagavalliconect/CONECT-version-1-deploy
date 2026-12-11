import 'package:flutter/material.dart';
import 'theme_state.dart';

/// Shared colors for widgets that have not migrated to Theme.of(context).
/// Brand and surface colors follow the active institution theme.
class AppColors {
  AppColors._();

  static const Color _defaultPrimary = Color(0xFF0F172A);
  static const Color _defaultSecondary = Color(0xFF1E293B);
  static const Color _defaultAccent = Color(0xFF2563EB);
  static const Color _defaultBackground = Color(0xFFF7F8FA);
  static const Color _defaultSurface = Color(0xFFFFFFFF);
  static const Color _defaultText = Color(0xFF1F1B1C);

  static Color _primary = _defaultPrimary;
  static Color _secondary = _defaultSecondary;
  static Color _accent = _defaultAccent;
  static Color _background = _defaultBackground;
  static Color _surface = _defaultSurface;
  static Color _text = _defaultText;

  static void setTheme(AppThemeState theme) {
    _primary = theme.primaryColor;
    _secondary = theme.secondaryColor;
    _accent = theme.accentColor;
    _background = theme.backgroundColor;
    _surface = theme.surfaceColor;
    _text = theme.textColor;
  }

  static Color get primary => _primary;
  static Color get primaryLight => Color.lerp(_primary, Colors.white, 0.18)!;
  static Color get secondary => _secondary;
  static Color get accent => _accent;
  static Color get background => _background;
  static Color get surface => _surface;
  static Color get surfaceAlt =>
      Color.alphaBlend(Colors.black.withValues(alpha: 0.03), _surface);
  static Color get card => surface;

  static Color get textPrimary => _text;
  static Color get textMuted => Color.alphaBlend(
        Colors.black.withValues(alpha: 0.5),
        _text,
      );
  static Color get textSecondary => textMuted;
  static Color get textOnPrimary =>
      _primary.computeLuminance() > 0.42 ? Colors.black : Colors.white;
  static const Color textWhite = Color(0xFFFFFFFF);

  static const Color border = Color(0xFFE5E7EB);

  static const Color success = Color(0xFF16865B);
  static const Color warning = Color(0xFFD99A22);
  static const Color danger = Color(0xFFD64545);
  static const Color error = danger;
  static const Color info = Color(0xFF3577C8);
  static const Color orange = Color(0xFFC2591F);
  static const Color purple = Color(0xFF6A3E86);

  static LinearGradient get primaryGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [_primary, _secondary],
      );

  static LinearGradient get aiBannerGradient => LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [_primary, _accent],
      );
}
