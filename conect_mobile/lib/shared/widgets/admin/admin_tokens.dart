import 'package:flutter/material.dart';
import '../../../core/theme/theme_tokens.dart';

class AdminSpacing {
  AdminSpacing._();
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
}

class AdminRadius {
  AdminRadius._();
  static const double card = 12;
  static const double control = 10;
  static const double pill = 999;
}

class AdminSizes {
  AdminSizes._();
  static const double buttonHeight = 46;
  static const double inputHeight = 48;
  static const double tableRowHeight = 58;
  static const double tableHeaderHeight = 48;
  static const double icon = 20;
  static const double statCardHeight = 132;
  static const double topBarHeight = 64;
  static const double sidebarWidth = 264;
  static const double sidebarCollapsed = 72;
  static const double maxContentWidth = 1440;
}

class AdminBreakpoints {
  AdminBreakpoints._();
  static const double mobile = 600;
  static const double desktop = 1024;
}

enum AdminScreen { mobile, tablet, desktop }

class AdminLayout {
  AdminLayout._();
  static AdminScreen screenOf(double width) {
    if (width < AdminBreakpoints.mobile) return AdminScreen.mobile;
    if (width < AdminBreakpoints.desktop) return AdminScreen.tablet;
    return AdminScreen.desktop;
  }

  static double pagePadding(double width) {
    switch (screenOf(width)) {
      case AdminScreen.mobile:
        return 16;
      case AdminScreen.tablet:
        return 20;
      case AdminScreen.desktop:
        return 24;
    }
  }

  static int columns(double width,
      {int desktop = 4, int tablet = 2, int mobile = 1}) {
    switch (screenOf(width)) {
      case AdminScreen.mobile:
        return mobile;
      case AdminScreen.tablet:
        return tablet;
      case AdminScreen.desktop:
        return desktop;
    }
  }
}

class AdminColors {
  AdminColors._();
  static const Color warning = Color(0xFFD97706);
  static const Color info = Color(0xFF2563EB);
}

enum AdminTone { primary, success, warning, danger, info, neutral }

extension AdminToneX on AdminTone {
  Color color(ThemeTokens t) {
    switch (this) {
      case AdminTone.primary:
        return t.primary;
      case AdminTone.success:
        return t.success;
      case AdminTone.warning:
        return AdminColors.warning;
      case AdminTone.danger:
        return t.danger;
      case AdminTone.info:
        return AdminColors.info;
      case AdminTone.neutral:
        return t.textMuted;
    }
  }

  Color tint(ThemeTokens t) => color(t).withOpacity(0.12);
}

class AdminText {
  AdminText._();
  static TextStyle pageTitle(ThemeTokens t, {bool compact = false}) =>
      TextStyle(
          fontSize: compact ? 22 : 26,
          fontWeight: FontWeight.w600,
          height: 1.25,
          letterSpacing: -0.3,
          color: t.textPrimary);
  static TextStyle sectionTitle(ThemeTokens t) => TextStyle(
      fontSize: 18,
      fontWeight: FontWeight.w600,
      height: 1.3,
      color: t.textPrimary);
  static TextStyle cardTitle(ThemeTokens t) => TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w500,
      height: 1.3,
      color: t.textPrimary);
  static TextStyle body(ThemeTokens t) => TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w400,
      height: 1.45,
      color: t.textPrimary);
  static TextStyle bodyStrong(ThemeTokens t) => TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w500,
      height: 1.45,
      color: t.textPrimary);
  static TextStyle caption(ThemeTokens t) => TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w400,
      height: 1.4,
      color: t.textMuted);
  static TextStyle label(ThemeTokens t) => TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w500,
      height: 1.3,
      color: t.textPrimary);
  static TextStyle tableHeader(ThemeTokens t) => TextStyle(
      fontSize: 12.5,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.2,
      color: t.textMuted);
  static TextStyle metric(ThemeTokens t) => TextStyle(
      fontSize: 26,
      fontWeight: FontWeight.w600,
      height: 1.2,
      color: t.textPrimary);
  static const TextStyle button =
      TextStyle(fontSize: 14, fontWeight: FontWeight.w600);
  static const TextStyle badge =
      TextStyle(fontSize: 12, fontWeight: FontWeight.w600);
}

class AdminFormat {
  AdminFormat._();
  static String date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  static String dateShort(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${(d.year % 100).toString().padLeft(2, '0')}';
  static String time(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  static String currencyInr(num value) {
    final s = value.round().abs().toString();
    String out;
    if (s.length <= 3) {
      out = s;
    } else {
      final last3 = s.substring(s.length - 3);
      var rest = s.substring(0, s.length - 3);
      final parts = <String>[];
      while (rest.length > 2) {
        parts.insert(0, rest.substring(rest.length - 2));
        rest = rest.substring(0, rest.length - 2);
      }
      if (rest.isNotEmpty) parts.insert(0, rest);
      out = '${parts.join(',')},$last3';
    }
    return '${value < 0 ? '-' : ''}₹$out';
  }
}
