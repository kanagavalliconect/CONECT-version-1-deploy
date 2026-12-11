import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

class CollegeColors {
  CollegeColors._();

  // ── Map to the global App Theme ──
  static const Color primary      = AppColors.primary;
  
  
  // Legacy aliases remain for existing college widgets.
  static const Color maroon       = AppColors.primary;
  static const Color maroonDark   = AppColors.secondary;
  static const Color maroonLight  = AppColors.primaryLight;
  static const Color maroonSoft   = AppColors.surfaceAlt; 

  static const Color gold         = AppColors.accent;
  static const Color textPrimary  = AppColors.textPrimary;
  static const Color textMuted    = AppColors.textMuted;
  static const Color border       = AppColors.border;
  static const Color surface      = AppColors.surface;
  static const Color background   = AppColors.background;

  static const Color success      = AppColors.success;
  static const Color warning      = AppColors.warning;
  static const Color danger       = AppColors.danger;

  static const LinearGradient maroonGradient = AppColors.primaryGradient;

  static Color statusColor(String status) {
    switch (status.toUpperCase()) {
      case 'ACTIVE':    return success;
      case 'PENDING':   return warning;
      case 'SUSPENDED': return danger;
      default:          return textMuted;
    }
  }
}
