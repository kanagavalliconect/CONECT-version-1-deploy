import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/conect_card.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../providers/careers_provider.dart';

class JobDetailsPage extends ConsumerWidget {
  final String jobId;
  final String? collegeId;
  const JobDetailsPage({super.key, required this.jobId, this.collegeId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jobsAsync = ref.watch(careersProvider(collegeId));

    return Scaffold(
      backgroundColor: AppColors.surfaceAlt,
      appBar: AppBar(
        foregroundColor: AppColors.textOnPrimary,
        backgroundColor: AppColors.primary,
        title: const Text('Job Details'),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Link copied to clipboard')),
              );
            },
          ),
        ],
      ),
      body: jobsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const Center(child: Text('Failed to load job')),
        data: (jobs) {
          final job = jobs.firstWhere((j) => j.id == jobId);
          final role = ref.watch(authProvider).user?.role;
          final isAdmin =
              role == 'COLLEGE_ADMIN' || role == 'SUPER_ADMIN';

          return Stack(
            children: [
              SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ─── HEADER ───
                    ConectCard(
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 64, height: 64,
                                decoration: BoxDecoration(
                                  gradient: AppColors.primaryGradient,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: const Icon(Icons.business_center, color: Colors.white, size: 32),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(job.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                                    const SizedBox(height: 4),
                                    if (job.collegeName.isNotEmpty)
                                      Text(job.collegeName, style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 8, runSpacing: 8,
                            children: [
                              _pill('📍 On-site', AppColors.primary),
                              _pill('⏰ Full-time', AppColors.success),
                              _pill('🎯 ${job.experience}', AppColors.warning),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // ─── OVERVIEW ───
                    const Text('Job Overview', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 12),
                    ConectCard(
                      child: Column(
                        children: [
                          _row(Icons.currency_rupee, 'Salary', job.salaryRange),
                          const Divider(height: 20),
                          _row(Icons.timeline, 'Experience', job.experience),
                          const Divider(height: 20),
                          _row(Icons.work_outline, 'Job Type', job.type),
                          const Divider(height: 20),
                          _row(Icons.access_time, 'Posted', '2 days ago'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // ─── DESCRIPTION ───
                    const Text('About This Role', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    Text(job.description, style: const TextStyle(fontSize: 14, height: 1.6, color: AppColors.textPrimary)),
                    const SizedBox(height: 24),

                    // ─── REQUIREMENTS ───
                    const Text('Requirements', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 12),
                    ...job.requirements.map((r) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(color: AppColors.success.withOpacity(0.1), shape: BoxShape.circle),
                                child: const Icon(Icons.check, size: 12, color: AppColors.success),
                              ),
                              const SizedBox(width: 10),
                              Expanded(child: Text(r, style: const TextStyle(fontSize: 13, height: 1.5))),
                            ],
                          ),
                        )),
                    const SizedBox(height: 24),

                    // ─── BENEFITS ───
                    const Text('Why Join Us?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8, runSpacing: 8,
                      children: [
                        _benefit('🏥 Health Insurance'),
                        _benefit('📚 Learning Budget'),
                        _benefit('🏖️ Paid Leave'),
                        _benefit('🎯 Career Growth'),
                      ],
                    ),
                  ],
                ),
              ),
              
              // ─── STICKY APPLY / APPLICANTS BUTTON ───
              Positioned(
                left: 16, right: 16, bottom: 16,
                child: SizedBox(
                  height: 54,
                  child: isAdmin
                      ? ElevatedButton.icon(
                          onPressed: () {
                            final cid = collegeId;
                            context.push(cid != null && cid.isNotEmpty
                                ? '/careers/${job.id}/applicants?collegeId=$cid'
                                : '/careers/${job.id}/applicants');
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16)),
                            elevation: 8,
                            shadowColor: AppColors.primary.withOpacity(0.5),
                          ),
                          icon: const Icon(Icons.groups_rounded, size: 20),
                          label: const Text('View Applicants',
                              style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700)),
                        )
                      : job.hasApplied
                          ? ElevatedButton.icon(
                              onPressed: null,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.success,
                                foregroundColor: Colors.white,
                                disabledBackgroundColor: AppColors.success,
                                disabledForegroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16)),
                                elevation: 0,
                              ),
                              icon: const Icon(Icons.check_circle_rounded,
                                  size: 20),
                              label: const Text('You applied',
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700)),
                            )
                          : ElevatedButton(
                              onPressed: () {
                                final cid = collegeId;
                                context.push(cid != null && cid.isNotEmpty
                                    ? '/careers/${job.id}/apply?collegeId=$cid'
                                    : '/careers/${job.id}/apply');
                              },
                              style: ElevatedButton.styleFrom(
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16)),
                                elevation: 8,
                                shadowColor: AppColors.primary.withOpacity(0.5),
                              ),
                              child: const Text('Apply for this Position',
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700)),
                            ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _row(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.textMuted),
        const SizedBox(width: 10),
        Text(label, style: const TextStyle(fontSize: 13, color: AppColors.textMuted, fontWeight: FontWeight.w600)),
        const Spacer(),
        Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
      ],
    );
  }

  Widget _pill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
      child: Text(text, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w700)),
    );
  }

  Widget _benefit(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.border)),
      child: Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}