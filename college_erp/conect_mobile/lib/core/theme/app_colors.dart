import 'package:flutter/material.dart';

/// Central brand and surface colors for the College application.
/// Includes aliases for legacy names so files
/// that still use `AppColors.card`, `textSecondary`, etc. compile.
class AppColors {
  AppColors._();

  // ─── BRAND ───
  static const Color primary = Color(0xFF0F172A);
  static const Color primaryLight = Color(0xFF334155);
  static const Color secondary = Color(0xFF1E293B);
  static const Color accent = Color(0xFF3B5B7A);

  // ─── SURFACES ───
  static const Color background = Color(0xFFF8FAFC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceAlt = Color(0xFFF1F5F9);

  // Aliases used by chat/events/dashboard (kept for compatibility)
  static const Color card = Color(0xFFFFFFFF);

  // ─── TEXT ───
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textMuted = Color(0xFF64748B);
  static const Color textSecondary = Color(0xFF64748B); // alias
  static const Color textOnPrimary = Color(0xFFFFFFFF);
  static const Color textWhite = Color(0xFFFFFFFF);

  // ─── BORDERS & SEMANTIC ───
  static const Color border = Color(0xFFE2E8F0);
  static const Color success = Color(0xFF3B5B7A);
  static const Color warning = Color(0xFFB8860B);
  static const Color danger = Color(0xFFB71C1C);
  static const Color orange = Color(0xFFC2591F);
  static const Color purple = Color(0xFF6A3E86);

  // ─── GRADIENTS ───
  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primary, secondary],
  );

  static const LinearGradient aiBannerGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [primary, accent],
  );

  static const LinearGradient maroonGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primary, secondary],
  );
}
