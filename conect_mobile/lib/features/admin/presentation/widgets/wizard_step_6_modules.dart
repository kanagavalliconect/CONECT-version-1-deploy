import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../providers/add_institution_provider.dart';
import 'wizard_shared_widgets.dart';

class WizardStep6Modules extends ConsumerStatefulWidget {
  const WizardStep6Modules({super.key});
  @override
  ConsumerState<WizardStep6Modules> createState() => _WizardStep6ModulesState();
}

class _WizardStep6ModulesState extends ConsumerState<WizardStep6Modules> {
  static const _modules = [
    _Mod(
      key: 'diary',
      name: 'Digital School Diary',
      desc: 'Daily activities, notes, and student journal',
      icon: Icons.menu_book_rounded,
    ),
    _Mod(
      key: 'attendance',
      name: 'Biometric & QR Attendance',
      desc: 'Fingerprint, face, and QR-based entry logging',
      icon: Icons.fingerprint_rounded,
    ),
    _Mod(
      key: 'fees',
      name: 'Fee Payment & Installments',
      desc: 'Online fee collection with EMI options',
      icon: Icons.receipt_long_rounded,
    ),
    _Mod(
      key: 'lms',
      name: 'LMS & Interactive Quizzes',
      desc: 'Lesson plans, homework, and gamified quizzes',
      icon: Icons.school_rounded,
    ),
    _Mod(
      key: 'transport',
      name: 'Transport Fleet & Live GPS',
      desc: 'Real-time bus tracking for parents',
      icon: Icons.directions_bus_rounded,
    ),
    _Mod(
      key: 'library',
      name: 'Library & Barcode Catalog',
      desc: 'Book issue, return, and inventory tracking',
      icon: Icons.local_library_rounded,
    ),
    _Mod(
      key: 'hostel',
      name: 'Hostel & RFID Canteen',
      desc: 'Room allocation and smart meal cards',
      icon: Icons.bed_rounded,
    ),
    _Mod(
      key: 'discipline',
      name: 'Discipline & Merit/Demerit',
      desc: 'Behaviour tracking with reward system',
      icon: Icons.balance_rounded,
    ),
    _Mod(
      key: 'camera',
      name: 'Live Camera Grooming Scanner',
      desc: 'AI-powered grooming and uniform checks',
      icon: Icons.videocam_rounded,
    ),
    _Mod(
      key: 'feed_ads',
      name: 'Campus Feed Advertisement',
      desc: 'Sponsored posts in the campus social feed',
      icon: Icons.campaign_rounded,
    ),
    _Mod(
      key: 'feed',
      name: 'Campus Feed',
      desc: 'Campus posts, photos, and videos',
      icon: Icons.dynamic_feed_rounded,
    ),
    _Mod(
      key: 'careers',
      name: 'Campus Careers',
      desc: 'Browse and manage campus opportunities',
      icon: Icons.work_rounded,
    ),
    _Mod(
      key: 'admission_crm',
      name: 'Admission & CRM Pipeline',
      desc: 'Lead management and enrollment funnel',
      icon: Icons.person_add_rounded,
    ),
    _Mod(
      key: 'payroll',
      name: 'Staff Profiles & Payroll',
      desc: 'Employee records, slips, and attendance',
      icon: Icons.payments_rounded,
    ),
  ];

  @override
  void initState() {
    super.initState();
    // Enable all modules by default
    Future.microtask(() {
      final s = ref.read(addInstitutionProvider);
      if (s.modules.isEmpty) {
        final defaults = {for (final m in _modules) m.key: true};
        ref.read(addInstitutionProvider.notifier).update(
              (s) => s.copyWith(modules: defaults),
            );
      }
    });
  }

  void _toggle(String key) {
    HapticFeedback.selectionClick();
    final s = ref.read(addInstitutionProvider);
    final newModules = Map<String, bool>.from(s.modules);
    newModules[key] = !(newModules[key] ?? false);
    ref.read(addInstitutionProvider.notifier).update(
          (s) => s.copyWith(modules: newModules),
        );
  }

  void _selectAll(bool enable) {
    HapticFeedback.mediumImpact();
    final newModules = {for (final m in _modules) m.key: enable};
    ref.read(addInstitutionProvider.notifier).update(
          (s) => s.copyWith(modules: newModules),
        );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(addInstitutionProvider);
    final enabledCount = s.modules.values.where((v) => v == true).length;
    final allEnabled = enabledCount == _modules.length;
    final noneEnabled = enabledCount == 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WizardSectionTitle(
          title: 'Configure Modules',
          subtitle: '$enabledCount of ${_modules.length} modules enabled',
        ),

        // Select all / disable all
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: allEnabled ? null : () => _selectAll(true),
                icon: const Icon(Icons.check_circle_outline, size: 18),
                label: const Text('Select All'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.success,
                  side: BorderSide(
                    color: allEnabled ? AppColors.border : AppColors.success,
                  ),
                  minimumSize: const Size(0, 44),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: noneEnabled ? null : () => _selectAll(false),
                icon: const Icon(Icons.cancel_outlined, size: 18),
                label: const Text('Disable All'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.danger,
                  side: BorderSide(
                    color: noneEnabled ? AppColors.border : AppColors.danger,
                  ),
                  minimumSize: const Size(0, 44),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Modules list
        ..._modules.map((m) {
          final enabled = s.modules[m.key] == true;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: enabled
                    ? AppColors.primary.withOpacity(0.04)
                    : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: enabled
                      ? AppColors.primary.withOpacity(0.3)
                      : AppColors.border,
                  width: 1.2,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: enabled
                          ? AppColors.primary.withOpacity(0.12)
                          : AppColors.surfaceAlt,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      m.icon,
                      color: enabled ? AppColors.primary : AppColors.textMuted,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.name,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: enabled
                                ? AppColors.textPrimary
                                : AppColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          m.desc,
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: enabled,
                    onChanged: (_) => _toggle(m.key),
                    activeColor: AppColors.primary,
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _Mod {
  final String key;
  final String name;
  final String desc;
  final IconData icon;
  const _Mod({
    required this.key,
    required this.name,
    required this.desc,
    required this.icon,
  });
}
