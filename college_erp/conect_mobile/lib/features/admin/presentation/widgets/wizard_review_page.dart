import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../providers/add_institution_provider.dart';

class WizardReviewPage extends ConsumerWidget {
  final VoidCallback? onEditStep1;
  final VoidCallback? onEditStep2;
  final VoidCallback? onEditStep3;

  const WizardReviewPage({
    super.key,
    this.onEditStep1,
    this.onEditStep2,
    this.onEditStep3,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(addInstitutionProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Review Your Institution',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Please verify all details before registering',
          style: TextStyle(
            fontSize: 13,
            color: AppColors.textMuted,
          ),
        ),
        const SizedBox(height: 20),

        // Section 1: Basic Info
        _reviewSection(
          title: 'Basic Information',
          icon: Icons.business_rounded,
          onEdit: onEditStep1,
          rows: [
            ('School Name', s.name.isEmpty ? 'Not set' : s.name),
            ('Code', s.code.isEmpty ? 'Not set' : s.code),
            ('Type', s.type),
            if (s.board.isNotEmpty) ('Board', s.board),
            if (s.establishedYear != null)
              ('Established', s.establishedYear!),
            if (s.description.isNotEmpty)
              ('Description', s.description),
          ],
        ),

        // Section 2: Contact
        _reviewSection(
          title: 'Contact & Address',
          icon: Icons.location_on_outlined,
          onEdit: onEditStep2,
          rows: [
            if (s.email.isNotEmpty) ('Email', s.email),
            if (s.phone.isNotEmpty) ('Phone', s.phone),
            if (s.addressLine1.isNotEmpty)
              (
                'Address',
                [
                  s.addressLine1,
                  if (s.addressLine2.isNotEmpty) s.addressLine2,
                  if (s.city.isNotEmpty) s.city,
                  if (s.state.isNotEmpty) s.state,
                  s.country,
                  if (s.pincode.isNotEmpty) s.pincode,
                ].join(', ')
              ),
          ],
        ),

        // Section 3: Admin
        _reviewSection(
          title: 'Administrator',
          icon: Icons.person_outline,
          onEdit: onEditStep3,
          rows: [
            ('Name', s.adminName),
            ('Email', s.adminEmail),
            ('Username', s.adminUsername),
          ],
        ),

        // Section 4: Academic
        _reviewSection(
          title: 'Academic Info',
          icon: Icons.school_outlined,
          rows: [
            ('Academic Year', s.academicYear),
            if (s.classesOffered.isNotEmpty)
              ('Classes', s.classesOffered.join(', ')),
            if (s.sections.isNotEmpty)
              ('Sections', s.sections.join(', ')),
            ('Medium', s.medium),
            if (s.studentCapacity != null)
              ('Students', s.studentCapacity!),
            if (s.staffCapacity != null)
              ('Staff', s.staffCapacity!),
            ('Working Days', s.workingDays.join(', ')),
          ],
        ),

        // Section 5: Subscription
        _reviewSection(
          title: 'Subscription',
          icon: Icons.workspace_premium_outlined,
          rows: [
            ('Plan', s.subscriptionPlan),
            if (s.subscriptionStart != null)
              (
                'Start Date',
                '${s.subscriptionStart!.day}/${s.subscriptionStart!.month}/${s.subscriptionStart!.year}'
              ),
            if (s.subscriptionEnd != null)
              (
                'Expiry',
                '${s.subscriptionEnd!.day}/${s.subscriptionEnd!.month}/${s.subscriptionEnd!.year}'
              ),
            ('Status', s.status),
          ],
        ),

        // Section 6: Modules
        _reviewSection(
          title: 'Modules (${s.modules.values.where((v) => v == true).length} enabled)',
          icon: Icons.tune_rounded,
          rows: [
            for (final entry in s.modules.entries)
              (entry.key, entry.value ? 'Enabled' : 'Disabled'),
          ],
        ),

        const SizedBox(height: 8),

        // Confirmation checkbox
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.06),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: AppColors.primary.withOpacity(0.2),
            ),
          ),
          child: const Row(
            children: [
              Icon(
                Icons.verified_user_outlined,
                color: AppColors.primary,
                size: 20,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'I confirm that the institution information provided is accurate and I have authority to register this school.',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _reviewSection({
    required String title,
    required IconData icon,
    required List<(String, String)> rows,
    VoidCallback? onEdit,
  }) {
    if (rows.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: AppColors.primary, size: 18),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
                const Spacer(),
                if (onEdit != null)
                  TextButton.icon(
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit, size: 14),
                    label: const Text(
                      'Edit',
                      style: TextStyle(fontSize: 12),
                    ),
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: Size.zero,
                      tapTargetSize:
                          MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            ...rows.map(
              (r) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 110,
                      child: Text(
                        r.$1,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        r.$2,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}