import 'package:flutter/material.dart';

import '../../../../core/theme/theme_tokens.dart';
import 'app_colors.dart';

class ExamColors {
  ExamColors._();

  // Default Conect brand colors
  static Color get primary => AppColors.primary;
  static Color get primaryDark => AppColors.secondary;

  // Background and surfaces
  static const Color background = Color(0xFFF7F8FA);
  static const Color surface = Color(0xFFFFFFFF);

  // Text colors
  static const Color textPrimary = Color(0xFF202124);
  static const Color textSecondary = Color(0xFF687386);

  // Borders
  static const Color border = Color(0xFFE5E7EB);

  // Status colors
  static const Color success = Color(0xFF16865B);
  static const Color warning = Color(0xFFD99A22);
  static const Color error = Color(0xFFD64545);
  static const Color info = Color(0xFF3577C8);
}

class ExamTheme {
  ExamTheme._();

  // --------------------------------------------------
  // DEFAULT APP BAR THEME
  // --------------------------------------------------

  static AppBarTheme get appBarTheme => AppBarTheme(
        backgroundColor: ExamColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(
          color: Colors.white,
          size: 22,
        ),
        actionsIconTheme: IconThemeData(
          color: Colors.white,
          size: 22,
        ),
        titleTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 19,
          fontWeight: FontWeight.w600,
        ),
      );

  // --------------------------------------------------
  // DEFAULT PRIMARY BUTTON
  // --------------------------------------------------

  static ButtonStyle get primaryButton => ElevatedButton.styleFrom(
        backgroundColor: ExamColors.primary,
        foregroundColor: Colors.white,
        disabledBackgroundColor: ExamColors.primary.withValues(alpha: 0.4),
        disabledForegroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 14,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        textStyle: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 14,
        ),
      );

  // --------------------------------------------------
  // DEFAULT SECONDARY BUTTON
  // --------------------------------------------------

  static ButtonStyle get secondaryButton => OutlinedButton.styleFrom(
        foregroundColor: ExamColors.primary,
        backgroundColor: Colors.white,
        side: BorderSide(
          color: ExamColors.primary,
          width: 1,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 13,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        textStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      );

  // --------------------------------------------------
  // CARD DECORATION
  // --------------------------------------------------

  static BoxDecoration get cardDecoration => BoxDecoration(
        color: ExamColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: ExamColors.border,
        ),
      );

  // --------------------------------------------------
  // DYNAMIC APP BAR THEME
  // --------------------------------------------------

  static AppBarTheme appBarThemeWith(ThemeTokens t) {
    return AppBarTheme(
      backgroundColor: t.primary,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      iconTheme: const IconThemeData(
        color: Colors.white,
        size: 22,
      ),
      actionsIconTheme: const IconThemeData(
        color: Colors.white,
        size: 22,
      ),
      titleTextStyle: const TextStyle(
        color: Colors.white,
        fontSize: 19,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  // --------------------------------------------------
  // DYNAMIC PRIMARY BUTTON
  // --------------------------------------------------

  static ButtonStyle primaryButtonWith(ThemeTokens t) {
    return ElevatedButton.styleFrom(
      backgroundColor: t.primary,
      foregroundColor: Colors.white,
      disabledBackgroundColor: t.primary.withValues(alpha: 0.4),
      disabledForegroundColor: Colors.white,
      elevation: 0,
      padding: const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 14,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
      ),
      textStyle: const TextStyle(
        fontWeight: FontWeight.w600,
        fontSize: 14,
      ),
    );
  }

  // --------------------------------------------------
  // DYNAMIC SECONDARY BUTTON
  // --------------------------------------------------

  static ButtonStyle secondaryButtonWith(ThemeTokens t) {
    return OutlinedButton.styleFrom(
      foregroundColor: t.primary,
      backgroundColor: t.surface,
      side: BorderSide(
        color: t.primary,
        width: 1,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: 13,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
      ),
      textStyle: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  // --------------------------------------------------
  // DYNAMIC CARD DECORATION
  // --------------------------------------------------

  static BoxDecoration cardDecorationWith(ThemeTokens t) {
    return BoxDecoration(
      color: t.surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(
        color: t.border,
      ),
    );
  }

  // --------------------------------------------------
  // DYNAMIC INPUT DECORATION
  // --------------------------------------------------

  static InputDecorationTheme inputDecorationThemeWith(ThemeTokens t) {
    return InputDecorationTheme(
      filled: true,
      fillColor: t.surface,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 14,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: t.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: t.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(
          color: t.primary,
          width: 1.5,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(
          color: ExamColors.error,
        ),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(
          color: ExamColors.error,
          width: 1.5,
        ),
      ),
      labelStyle: TextStyle(color: t.textSecondary),
      hintStyle: TextStyle(color: t.textSecondary),
    );
  }

  // --------------------------------------------------
  // DYNAMIC TAB BAR THEME
  // --------------------------------------------------

  static TabBarThemeData tabBarThemeWith(ThemeTokens t) {
    return TabBarThemeData(
      labelColor: Colors.white,
      unselectedLabelColor: t.textSecondary,
      indicator: BoxDecoration(
        color: t.primary,
        borderRadius: BorderRadius.circular(8),
      ),
      labelStyle: const TextStyle(
        fontWeight: FontWeight.w600,
        fontSize: 13,
      ),
      unselectedLabelStyle: const TextStyle(
        fontWeight: FontWeight.w500,
        fontSize: 13,
      ),
    );
  }
}
