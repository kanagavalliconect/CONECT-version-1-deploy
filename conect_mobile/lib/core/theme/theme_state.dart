
import 'package:flutter/material.dart';

class AppThemeState {
  final String themeName;
  final Color primaryColor;
  final Color secondaryColor;
  final Color accentColor;
  final Color sidebarColor;
  final Color backgroundColor;
  final Color surfaceColor;
  final Color textColor;
  final String themeMode; // 'light' | 'dark'

  // Default Conect slate navy palette.
  static const Color defaultPrimaryColor = Color(0xFF0F172A);
  static const Color defaultSecondaryColor = Color(0xFF1E293B);
  static const Color defaultAccentColor = Color(0xFF2563EB);
  static const Color defaultSidebarColor = Color(0xFF0F172A);
  static const Color defaultBackgroundColor = Color(0xFFF7F8FA);
  static const Color defaultSurfaceColor = Color(0xFFFFFFFF);
  static const Color defaultTextColor = Color(0xFF1F1B1C);

  const AppThemeState({
    this.themeName = 'Default',
    this.primaryColor = defaultPrimaryColor,
    this.secondaryColor = defaultSecondaryColor,
    this.accentColor = defaultAccentColor,
    this.sidebarColor = defaultSidebarColor,
    this.backgroundColor = defaultBackgroundColor,
    this.surfaceColor = defaultSurfaceColor,
    this.textColor = defaultTextColor,
    this.themeMode = 'light',
  });

  factory AppThemeState.fromJson(Map<String, dynamic> json) {
    Color parse(String? hex, Color fallback) {
      if (hex == null || hex.trim().isEmpty) {
        return fallback;
      }

      try {
        final clean = hex.trim().replaceFirst('#', '');

        if (clean.length == 6) {
          return Color(
            int.parse('FF$clean', radix: 16),
          );
        }

        if (clean.length == 8) {
          return Color(
            int.parse(clean, radix: 16),
          );
        }
      } catch (_) {
        return fallback;
      }

      return fallback;
    }

    return AppThemeState(
      themeName: json['themeName']?.toString() ?? 'Default',

      primaryColor: parse(
        json['primaryColor']?.toString(),
        defaultPrimaryColor,
      ),

      secondaryColor: parse(
        json['secondaryColor']?.toString(),
        defaultSecondaryColor,
      ),

      accentColor: parse(
        json['accentColor']?.toString(),
        defaultAccentColor,
      ),

      sidebarColor: parse(
        json['sidebarColor']?.toString(),
        defaultSidebarColor,
      ),

      backgroundColor: parse(
        json['backgroundColor']?.toString(),
        defaultBackgroundColor,
      ),

      surfaceColor: parse(
        json['surfaceColor']?.toString(),
        defaultSurfaceColor,
      ),

      textColor: parse(
        json['textColor']?.toString(),
        defaultTextColor,
      ),

      themeMode: json['themeMode']?.toString() ?? 'light',
    );
  }

  /// Returns the default Conect theme.
  static AppThemeState defaultTheme() {
    return const AppThemeState();
  }

  /// Converts the theme into the existing API-compatible JSON structure.
  Map<String, dynamic> toJson() {
    String colorToHex(Color color) {
      return '#${color.toARGB32().toRadixString(16).substring(2).toUpperCase()}';
    }

    return {
      'themeName': themeName,
      'primaryColor': colorToHex(primaryColor),
      'secondaryColor': colorToHex(secondaryColor),
      'accentColor': colorToHex(accentColor),
      'sidebarColor': colorToHex(sidebarColor),
      'backgroundColor': colorToHex(backgroundColor),
      'surfaceColor': colorToHex(surfaceColor),
      'textColor': colorToHex(textColor),
      'themeMode': themeMode,
    };
  }
}
