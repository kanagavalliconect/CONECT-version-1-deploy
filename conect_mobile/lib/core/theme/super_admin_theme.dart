
import 'package:flutter/material.dart';

class SuperAdminTheme {
  // --------------------------------------------------
  // DEFAULT CONECT BRAND COLORS
  // --------------------------------------------------

  static const Color maroonPrimary = Color(0xFF0F172A);
  static const Color maroonDark = Color(0xFF1E293B);
  static const Color maroonLight = Color(0xFF334155);

  // --------------------------------------------------
  // BACKGROUND AND SURFACE COLORS
  // --------------------------------------------------

  static const Color background = Color(0xFFF7F8FA);
  static const Color surface = Color(0xFFFFFFFF);

  // --------------------------------------------------
  // TEXT COLORS
  // --------------------------------------------------

  static const Color textPrimary = Color(0xFF1F1B1C);
  static const Color textMuted = Color(0xFF757575);
  static const Color textOnPrimary = Colors.white;

  // --------------------------------------------------
  // BORDER AND DIVIDER COLORS
  // --------------------------------------------------

  static const Color border = Color(0xFFE0E0E0);

  // --------------------------------------------------
  // STATUS COLORS
  // --------------------------------------------------

  static const Color success = Color(0xFF2E7D32);
  static const Color warning = Color(0xFFED6C02);
  static const Color danger = Color(0xFFC62828);

  // --------------------------------------------------
  // COMMON UI COLORS
  // --------------------------------------------------

  static const Color appBarBackground = maroonPrimary;
  static const Color appBarForeground = Colors.white;

  static const Color primaryButtonBackground = maroonPrimary;
  static const Color primaryButtonForeground = Colors.white;

  static const Color selectedNavigationBackground = maroonPrimary;
  static const Color selectedNavigationForeground = Colors.white;

  static const Color unselectedNavigationForeground = Color(0xFF757575);

  // --------------------------------------------------
  // GRADIENT
  // --------------------------------------------------

  static LinearGradient get primaryGradient => const LinearGradient(
        colors: [
          maroonPrimary,
          maroonDark,
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  // --------------------------------------------------
  // THEME DATA
  // --------------------------------------------------

  static ThemeData get themeData {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: background,

      colorScheme: const ColorScheme.light(
        primary: maroonPrimary,
        onPrimary: Colors.white,
        secondary: maroonLight,
        onSecondary: Colors.white,
        surface: surface,
        onSurface: textPrimary,
        error: danger,
        onError: Colors.white,
      ),

      appBarTheme: const AppBarTheme(
        backgroundColor: maroonPrimary,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(
          color: Colors.white,
        ),
        actionsIconTheme: IconThemeData(
          color: Colors.white,
        ),
        titleTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 19,
          fontWeight: FontWeight.w600,
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: maroonPrimary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: maroonPrimary.withOpacity(0.45),
          disabledForegroundColor: Colors.white70,
          elevation: 0,
          padding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 14,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: maroonPrimary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: maroonPrimary.withOpacity(0.45),
          disabledForegroundColor: Colors.white70,
          elevation: 0,
          padding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 14,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: maroonPrimary,
          side: const BorderSide(
            color: maroonPrimary,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 13,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(
            color: border,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(
            color: border,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(
            color: maroonPrimary,
            width: 1.5,
          ),
        ),
        labelStyle: const TextStyle(
          color: textMuted,
        ),
        hintStyle: const TextStyle(
          color: textMuted,
        ),
      ),

      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(
            color: border,
          ),
        ),
      ),

      dividerTheme: const DividerThemeData(
        color: border,
        thickness: 1,
        space: 1,
      ),

      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }
}
