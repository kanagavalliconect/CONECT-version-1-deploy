
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'theme_provider.dart';
import 'theme_state.dart';

class ThemeTokens {
  final AppThemeState s;

  const ThemeTokens(this.s);

  // ------------------------------------------------------
  // DEFAULT CONECT BRAND
  // ------------------------------------------------------

  static const Color defaultBrandColor = Color(0xFF0F172A);

  static const Color defaultBrandDark = Color(0xFF1E293B);

  static const Color defaultBackground = Color(0xFFF7F8FA);

  // ------------------------------------------------------
  // PRIMARY THEME COLORS
  // ------------------------------------------------------

  Color get primary => s.primaryColor;

  Color get secondary => s.secondaryColor;

  Color get accent => s.accentColor;

  // ------------------------------------------------------
  // BACKGROUND COLORS
  // ------------------------------------------------------

  Color get background => s.backgroundColor;

  Color get surface => s.surfaceColor;

  Color get card => s.surfaceColor;

  Color get surfaceAlt => Color.alphaBlend(
        Colors.black.withOpacity(0.04),
        s.surfaceColor,
      );

  // ------------------------------------------------------
  // TEXT COLORS
  // ------------------------------------------------------

  Color get textPrimary => s.textColor;

  Color get textSecondary => _mute(s.textColor, 0.55);

  Color get textMuted => _mute(s.textColor, 0.55);

  Color get textOnPrimary => _onColor(s.primaryColor);

  // ------------------------------------------------------
  // CORPORATE HEADER
  // ------------------------------------------------------

  Color get header => s.primaryColor;

  Color get appBar => s.primaryColor;

  Color get appBarText => _onColor(s.primaryColor);

  Color get appBarIcon => _onColor(s.primaryColor);

  // ------------------------------------------------------
  // BUTTON COLORS
  // ------------------------------------------------------

  Color get buttonPrimary => s.primaryColor;

  Color get buttonText => _onColor(s.primaryColor);

  Color get buttonDisabled => _mute(s.primaryColor, 0.45);

  Color get buttonDisabledText => Colors.white70;

  // ------------------------------------------------------
  // NAVIGATION COLORS
  // ------------------------------------------------------

  Color get sidebar => s.sidebarColor;

  Color get bottomNav => s.surfaceColor;

  Color get navigationBackground => s.surfaceColor;

  Color get selectedItem => s.primaryColor;

  Color get selectedNavigation => s.primaryColor;

  Color get selectedNavigationText => _onColor(s.primaryColor);

  Color get unselectedItem => _mute(s.textColor, 0.55);

  // ------------------------------------------------------
  // BORDER
  // ------------------------------------------------------

  Color get border => _mute(s.textColor, 0.12);

  Color get divider => _mute(s.textColor, 0.12);

  // ------------------------------------------------------
  // GRADIENT
  // ------------------------------------------------------

  LinearGradient get primaryGradient => LinearGradient(
        colors: [
          s.primaryColor,
          _darken(s.primaryColor, 0.15),
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  // ------------------------------------------------------
  // STATUS COLORS
  // ------------------------------------------------------

  Color get success => const Color(0xFF2E7D32);

  Color get warning => const Color(0xFFED6C02);

  Color get danger => const Color(0xFFC62828);

  Color get orange => const Color(0xFFF97316);

  Color get purple => const Color(0xFF8B5CF6);

  // ------------------------------------------------------
  // HELPERS
  // ------------------------------------------------------

  Color _mute(Color base, double amount) {
    return Color.alphaBlend(
      Colors.black.withOpacity(amount),
      base,
    );
  }

  Color _darken(Color color, double amount) {
    final hsl = HSLColor.fromColor(color);

    return hsl
        .withLightness(
          (hsl.lightness - amount).clamp(0.0, 1.0),
        )
        .toColor();
  }

  Color _onColor(Color color) =>
      color.computeLuminance() > 0.42 ? Colors.black : Colors.white;
}

// --------------------------------------------------------
// CENTRALIZED THEME TOKENS PROVIDER
// --------------------------------------------------------

final themeTokensProvider = Provider<ThemeTokens>((ref) {
  return ThemeTokens(ref.watch(themeProvider));
});
