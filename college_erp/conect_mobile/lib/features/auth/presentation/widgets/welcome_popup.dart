import 'package:flutter/material.dart';
import 'package:conect_college_erp/core/theme/app_colors.dart';

/// Premium industry-standard welcome popup shown once per role on first login.
class WelcomePopup extends StatelessWidget {
  final String role;
  final String name;
  final String collegeName;

  const WelcomePopup({
    super.key,
    required this.role,
    required this.name,
    required this.collegeName,
  });

  @override
  Widget build(BuildContext context) {
    final config = _configFor(role);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      insetPadding: const EdgeInsets.all(24),
      child: Container(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Hero icon
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: config['color']!.withOpacity(0.10),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(config['icon'] as IconData, size: 30, color: config['color']),
            ),
            const SizedBox(height: 16),
            Text(
              config['title'] as String,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              config['subtitle'] as String,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.textMuted,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                style: FilledButton.styleFrom(
                  backgroundColor: config['color'] as Color,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'Get Started',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Map<String, dynamic> _configFor(String role) {
    final name = this.name;
    final college = collegeName;
    switch (role) {
      case 'COLLEGE_ADMIN':
        return {
          'title': 'Welcome to College Admin',
          'subtitle': 'Manage admissions, fees, staff, and reports at $college',
          'icon': Icons.admin_panel_settings_rounded,
          'color': AppColors.primary,
        };
      case 'COLLEGE_STUDENT':
      case 'STUDENT':
        return {
          'title': 'Welcome, $name!',
          'subtitle': 'Track your fees, attendance, timetable, and results at $college',
          'icon': Icons.school_rounded,
          'color': AppColors.primary,
        };
      case 'COLLEGE_FACULTY':
      case 'TEACHER':
        return {
          'title': 'Welcome, $name!',
          'subtitle': 'Manage classes, attendance, timetable, and student records at $college',
          'icon': Icons.co_present_rounded,
          'color': AppColors.primary,
        };
      case 'PARENT':
        return {
          'title': 'Welcome, $name!',
          'subtitle': 'Monitor your child\'s fees, attendance, and progress at $college',
          'icon': Icons.family_restroom_rounded,
          'color': AppColors.primary,
        };
      default:
        return {
          'title': 'Welcome',
          'subtitle': 'You are now signed in to $college',
          'icon': Icons.login_rounded,
          'color': AppColors.primary,
        };
    }
  }
}
