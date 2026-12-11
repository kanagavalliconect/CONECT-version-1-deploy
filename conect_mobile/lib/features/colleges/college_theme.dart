import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

class CollegeColors {
  CollegeColors._();

  static Color get primary => AppColors.primary;
  static Color get maroon => AppColors.primary;
  static Color get maroonDark => AppColors.secondary;
  static Color get maroonLight => AppColors.primaryLight;
  static Color get maroonSoft => AppColors.surfaceAlt;
  static Color get gold => AppColors.accent;
  static Color get textPrimary => AppColors.textPrimary;
  static Color get textMuted => AppColors.textMuted;
  static const Color border = AppColors.border;
  static Color get surface => AppColors.surface;
  static Color get background => AppColors.background;

  static const Color success = AppColors.success;
  static const Color warning = AppColors.warning;
  static const Color danger = AppColors.danger;

  static LinearGradient get maroonGradient => AppColors.primaryGradient;

  static Color statusColor(String status) {
    switch (status.toUpperCase()) {
      case 'ACTIVE':
        return success;
      case 'PENDING':
        return warning;
      case 'SUSPENDED':
        return danger;
      default:
        return textMuted;
    }
  }
}