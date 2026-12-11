import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../providers/records_providers.dart';
import '../widgets/transcript_view.dart';

/// Student self-service: view own SGPA/CGPA results and transcript.
/// Uses the signed-in student's `studentId` against `/api/exams/transcript`.
class StudentResultsPage extends ConsumerWidget {
  const StudentResultsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final studentId = user?.studentId;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        elevation: 0,
        title: const Text('My Results',
            style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: (studentId == null || studentId.isEmpty)
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Text(
                  'No student record is linked to this account.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textMuted),
                ),
              ),
            )
          : RefreshIndicator(
              color: AppColors.primary,
              onRefresh: () async {
                ref.invalidate(
                    transcriptProvider((studentId: studentId, collegeId: null)));
                await ref.read(
                    transcriptProvider(
                            (studentId: studentId, collegeId: null))
                        .future);
              },
              child: TranscriptView(studentId: studentId),
            ),
    );
  }
}