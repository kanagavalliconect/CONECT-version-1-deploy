import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/conect_card.dart';
import '../providers/campus_providers.dart';

class ReportCardPage extends ConsumerWidget {
  const ReportCardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reportAsync = ref.watch(reportCardProvider);

    return Scaffold(
      appBar: AppBar(
        foregroundColor: AppColors.textOnPrimary,
        backgroundColor: AppColors.primary,title: const Text('Report Card'),),
      body: reportAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('Failed to load report card', style: TextStyle(color: Colors.red)),
              const SizedBox(height: 8),
              ElevatedButton(onPressed: () => ref.invalidate(reportCardProvider), child: const Text('Retry')),
            ],
          ),
        ),
        data: (data) {
          final double gpa = data['gpa'] as double;
          final subjects = data['subjects'] as List<SubjectGrade>;

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(reportCardProvider),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // ─── GPA BANNER ───
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    gradient: AppColors.primaryGradient,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      const Text('Cumulative GPA', style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      Text(gpa.toStringAsFixed(1), style: const TextStyle(color: Colors.white, fontSize: 48, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(20)),
                        child: const Text('Current Term', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const Text('Subject-wise Performance', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                
                // ─── SUBJECTS ───
                if (subjects.isEmpty)
                  const Center(child: Padding(padding: EdgeInsets.all(32), child: Text('No grades available yet.')))
                else
                  ...subjects.map((s) {
                    Color color = AppColors.success;
                    if (s.percentage < 60) color = AppColors.danger;
                    else if (s.percentage < 75) color = AppColors.warning;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: ConectCard(
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(s.subject, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                  const SizedBox(height: 6),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: LinearProgressIndicator(
                                      value: s.percentage / 100,
                                      minHeight: 6,
                                      backgroundColor: AppColors.background,
                                      valueColor: AlwaysStoppedAnimation(color),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 16),
                            Text(s.grade, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: color)),
                            const SizedBox(width: 4),
                            Text('(${s.percentage}%)', style: const TextStyle(fontSize: 11, color: AppColors.textMuted, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          );
        },
      ),
    );
  }
}