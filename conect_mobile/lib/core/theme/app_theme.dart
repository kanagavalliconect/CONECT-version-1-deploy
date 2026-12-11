import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'theme_state.dart';

class AppTheme {
  AppTheme._();

  static const double radius = 16.0;
  static const double radiusSm = 12.0;
  static const double radiusXs = 8.0;

  static ThemeData fromState(AppThemeState t) {
    final isDark = t.themeMode == 'dark';
    final base = isDark
        ? ThemeData.dark(useMaterial3: true)
        : ThemeData.light(useMaterial3: true);
    final onPrimary = t.primaryColor.computeLuminance() > 0.42
        ? Colors.black
        : Colors.white;
    final onSurface = t.textColor;
    final surfaceAlt =
        Color.alphaBlend(Colors.black.withOpacity(0.03), t.surfaceColor);
    final border =
        Color.alphaBlend(Colors.black.withOpacity(0.08), t.surfaceColor);
    final muted = Color.alphaBlend(Colors.black.withOpacity(0.5), t.textColor);

    return base.copyWith(
      scaffoldBackgroundColor: t.backgroundColor,
      colorScheme: ColorScheme.fromSeed(
        seedColor: t.primaryColor,
        brightness: isDark ? Brightness.dark : Brightness.light,
      ).copyWith(
        primary: t.primaryColor,
        onPrimary: onPrimary,
        secondary: t.secondaryColor,
        surface: t.surfaceColor,
        onSurface: onSurface,
        error: const Color(0xFFC62828),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: t.primaryColor,
        foregroundColor: onPrimary,
        elevation: 0,
        scrolledUnderElevation: 1,
        shadowColor: const Color(0x14000000),
        systemOverlayStyle: t.primaryColor.computeLuminance() > 0.42
            ? SystemUiOverlayStyle.dark
            : SystemUiOverlayStyle.light,
        centerTitle: false,
        iconTheme: IconThemeData(color: onPrimary),
        titleTextStyle: TextStyle(
            color: onPrimary, fontSize: 18, fontWeight: FontWeight.w800),
      ),
      textTheme: base.textTheme
          .apply(bodyColor: onSurface, displayColor: onSurface)
          .copyWith(
            bodyMedium: TextStyle(fontSize: 14, height: 1.5, color: onSurface),
            bodySmall: TextStyle(fontSize: 12, color: muted),
            labelLarge:
                const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
      cardTheme: CardThemeData(
        color: t.surfaceColor,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: border, width: 1),
        ),
        margin: EdgeInsets.zero,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: t.primaryColor,
          foregroundColor: onPrimary,
          minimumSize: const Size(0, 50),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(radiusSm)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: t.primaryColor,
          foregroundColor: onPrimary,
          elevation: 0,
          minimumSize: const Size(0, 50),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(radiusSm)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: t.primaryColor,
          side: BorderSide(color: border, width: 1.5),
          minimumSize: const Size(0, 50),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(radiusSm)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: t.primaryColor),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceAlt,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        hintStyle: TextStyle(color: muted, fontSize: 14),
        prefixIconColor: muted,
        border: _border(border),
        enabledBorder: _border(border),
        focusedBorder: _border(t.primaryColor, width: 2),
        errorBorder: _border(const Color(0xFFC62828)),
        focusedErrorBorder: _border(const Color(0xFFC62828), width: 2),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: t.surfaceColor,
        selectedColor: t.primaryColor,
        side: BorderSide(color: border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(100)),
        labelStyle: TextStyle(
            color: onSurface, fontWeight: FontWeight.w600, fontSize: 13),
        secondaryLabelStyle: TextStyle(
            color: onPrimary, fontWeight: FontWeight.w700, fontSize: 13),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      ),
      dividerTheme: DividerThemeData(color: border, thickness: 1, space: 1),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: t.surfaceColor,
        indicatorColor: t.primaryColor.withOpacity(0.12),
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            color: selected ? t.primaryColor : muted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
              size: 22, color: selected ? t.primaryColor : muted);
        }),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: onSurface,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusSm)),
        contentTextStyle:
            TextStyle(color: t.surfaceColor, fontWeight: FontWeight.w600),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: t.surfaceColor,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: t.surfaceColor,
        surfaceTintColor: Colors.transparent,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: t.primaryColor,
        foregroundColor: onPrimary,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: t.surfaceColor,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          color: onSurface,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  static OutlineInputBorder _border(Color color, {double width = 1.5}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(radiusSm),
      borderSide: BorderSide(color: color, width: width),
    );
  }
}
