import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/homework_providers.dart';
import '../../data/models/homework_models.dart';
import '../../data/repositories/homework_repository.dart';
import '../../../../core/theme/app_colors.dart';

class HomeworkReviewsPage extends ConsumerWidget {
  const HomeworkReviewsPage({super.key});

  static Color get _primary => AppColors.primary;
  static const Color _background = Color(0xFFF7F8FA);
  static const Color _surface = Colors.white;
  static const Color _textPrimary = Color(0xFF202124);
  static const Color _textSecondary = Color(0xFF687386);
  static const Color _border = Color(0xFFE5E7EB);
  static Color get _lightMaroon => AppColors.primary.withValues(alpha: 0.08);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final assignmentsAsync = ref.watch(adminHomeworkAssignmentsProvider);

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _primary,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Homework Management',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () {
              ref.invalidate(adminHomeworkAssignmentsProvider);
            },
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: assignmentsAsync.when(
          loading: () => Center(
            child: CircularProgressIndicator(color: _primary),
          ),
          error: (error, _) => _buildErrorState(context, ref, error),
          data: (assignments) {
            if (assignments.isEmpty) {
              return RefreshIndicator(
                color: _primary,
                onRefresh: () => _refresh(ref),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(24),
                  children: [
                    const SizedBox(height: 120),
                    _emptyState(
                      icon: Icons.assignment_outlined,
                      title: 'No homework assignments found',
                      subtitle:
                          'Homework created by teachers will appear here.',
                    ),
                  ],
                ),
              );
            }

            final totalStudents = assignments.fold<int>(
              0,
              (sum, item) => sum + item.totalStudents,
            );

            final totalSubmitted = assignments.fold<int>(
              0,
              (sum, item) => sum + item.submittedCount,
            );

            final totalPending =
                (totalStudents - totalSubmitted).clamp(0, totalStudents);

            return RefreshIndicator(
              color: _primary,
              onRefresh: () => _refresh(ref),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
                children: [
                  _buildOverview(assignments.length),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _buildMiniStat(
                          'Students',
                          totalStudents.toString(),
                          Icons.groups_outlined,
                          _primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildMiniStat(
                          'Submitted',
                          totalSubmitted.toString(),
                          Icons.task_alt_rounded,
                          Colors.green.shade700,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildMiniStat(
                          'Pending',
                          totalPending.toString(),
                          Icons.pending_actions_rounded,
                          Colors.orange.shade800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'All Assignments',
                        style: TextStyle(
                          color: _textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${assignments.length} total',
                        style: const TextStyle(
                          color: _textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ...assignments.map((assignment) {
                    final pending =
                        (assignment.totalStudents - assignment.submittedCount)
                            .clamp(0, assignment.totalStudents);

                    return _buildAssignmentCard(
                      context,
                      ref,
                      assignment,
                      pending,
                    );
                  }),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(adminHomeworkAssignmentsProvider);
    await ref.read(adminHomeworkAssignmentsProvider.future);
  }

  Widget _buildOverview(int count) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _lightMaroon,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Container(
            height: 52,
            width: 52,
            decoration: BoxDecoration(
              color: _primary,
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Icon(
              Icons.assignment_turned_in_rounded,
              color: Colors.white,
              size: 27,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Homework Assignments',
                  style: TextStyle(
                    color: _textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  count.toString(),
                  style: TextStyle(
                    color: _primary,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Text(
                  'Manage and review student submissions',
                  style: TextStyle(
                    color: _textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniStat(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 14,
      ),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 21),
          const SizedBox(height: 10),
          Text(
            value,
            style: const TextStyle(
              color: _textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAssignmentCard(
    BuildContext context,
    WidgetRef ref,
    HomeworkAssignment assignment,
    int pending,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 13),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(
          dividerColor: Colors.transparent,
        ),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(
            horizontal: 15,
            vertical: 8,
          ),
          childrenPadding: const EdgeInsets.fromLTRB(15, 0, 15, 16),
          iconColor: _primary,
          collapsedIconColor: _textSecondary,
          leading: Container(
            height: 43,
            width: 43,
            decoration: BoxDecoration(
              color: _lightMaroon,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.assignment_outlined,
              color: _primary,
            ),
          ),
          title: Text(
            assignment.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 7),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${assignment.subject} • ${assignment.className} - ${assignment.section}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _textSecondary,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Teacher: ${assignment.teacherName}',
                  style: const TextStyle(
                    color: _textSecondary,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  '${assignment.submittedCount}/${assignment.totalStudents} students submitted',
                  style: TextStyle(
                    color: _primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          children: [
            const Divider(color: _border, height: 18),
            if (assignment.description.isNotEmpty) ...[
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  assignment.description,
                  style: const TextStyle(
                    color: _textPrimary,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ],
            Wrap(
              spacing: 7,
              runSpacing: 8,
              children: [
                _statChip(
                  'Total: ${assignment.totalStudents}',
                  _primary,
                ),
                _statChip(
                  'Submitted: ${assignment.submittedCount}',
                  Colors.green.shade700,
                ),
                _statChip(
                  'Pending: $pending',
                  Colors.orange.shade800,
                ),
                _statChip(
                  'Reviewed: ${assignment.reviewedCount}',
                  Colors.blue.shade700,
                ),
              ],
            ),
            if (assignment.dueDate != null) ...[
              const SizedBox(height: 13),
              Row(
                children: [
                  const Icon(
                    Icons.event_outlined,
                    size: 16,
                    color: _textSecondary,
                  ),
                  const SizedBox(width: 7),
                  Text(
                    'Due: ${assignment.dueDate}',
                    style: const TextStyle(
                      color: _textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Student Submissions',
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Consumer(
              builder: (context, ref, _) {
                final submissionsAsync = ref.watch(
                  adminHomeworkSubmissionsProvider(assignment.id),
                );

                return submissionsAsync.when(
                  loading: () => Padding(
                    padding: EdgeInsets.all(22),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: _primary,
                      ),
                    ),
                  ),
                  error: (error, _) => Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: _lightMaroon,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Failed to load submissions: $error',
                      style: TextStyle(
                        color: _primary,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  data: (submissions) {
                    if (submissions.isEmpty) {
                      return Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: _background,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Column(
                          children: [
                            Icon(
                              Icons.inbox_outlined,
                              color: _textSecondary,
                              size: 30,
                            ),
                            SizedBox(height: 8),
                            Text(
                              'No student submissions yet.',
                              style: TextStyle(
                                color: _textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    return Column(
                      children: submissions.map((submission) {
                        return _buildSubmissionTile(
                          context,
                          ref,
                          assignment.id,
                          submission,
                        );
                      }).toList(),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSubmissionTile(
    BuildContext context,
    WidgetRef ref,
    String assignmentId,
    HomeworkSubmission submission,
  ) {
    final isReviewed = submission.marks != null;

    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: _background,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: _lightMaroon,
            child: Icon(
              Icons.person_outline_rounded,
              color: _primary,
              size: 21,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  submission.studentName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Status: ${submission.status}',
                  style: const TextStyle(
                    color: _textSecondary,
                    fontSize: 11,
                  ),
                ),
                if (submission.marks != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    'Marks: ${submission.marks}',
                    style: const TextStyle(
                      color: _textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
                if (submission.feedback?.isNotEmpty == true) ...[
                  const SizedBox(height: 3),
                  Text(
                    'Feedback: ${submission.feedback}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
                const SizedBox(height: 7),
                _statChip(
                  isReviewed ? 'Reviewed' : 'Needs review',
                  isReviewed ? Colors.green.shade700 : Colors.orange.shade800,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Review submission',
            onPressed: () => _showReviewDialog(
              context,
              ref,
              assignmentId,
              submission,
            ),
            icon: Icon(
              Icons.rate_review_outlined,
              color: _primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color.withOpacity(0.09),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _emptyState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Column(
        children: [
          Icon(
            icon,
            size: 55,
            color: _textSecondary,
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _textSecondary,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(
    BuildContext context,
    WidgetRef ref,
    Object error,
  ) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_outlined,
              size: 48,
              color: _primary,
            ),
            const SizedBox(height: 14),
            const Text(
              'Unable to load homework',
              style: TextStyle(
                color: _textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              error.toString(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _textSecondary,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _primary,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                ref.invalidate(adminHomeworkAssignmentsProvider);
              },
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showReviewDialog(
    BuildContext context,
    WidgetRef ref,
    String assignmentId,
    HomeworkSubmission submission,
  ) async {
    final marksController = TextEditingController(
      text: submission.marks?.toString() ?? '',
    );

    final feedbackController = TextEditingController(
      text: submission.feedback ?? '',
    );

    bool saving = false;

    try {
      await showDialog(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                backgroundColor: _surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                title: Text(
                  'Review ${submission.studentName}',
                  style: const TextStyle(
                    color: _textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (submission.answer?.isNotEmpty == true) ...[
                        const Text(
                          'Student Answer',
                          style: TextStyle(
                            color: _textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          submission.answer!,
                          style: const TextStyle(
                            color: _textSecondary,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      if (submission.attachmentUrl?.isNotEmpty == true) ...[
                        Container(
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: _lightMaroon,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.attach_file_rounded,
                                color: _primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  submission.attachmentName ??
                                      'Student attachment available',
                                  style: TextStyle(
                                    color: _primary,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      TextField(
                        controller: marksController,
                        enabled: !saving,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: _dialogInputDecoration(
                          'Marks',
                          Icons.grade_outlined,
                        ),
                      ),
                      const SizedBox(height: 13),
                      TextField(
                        controller: feedbackController,
                        enabled: !saving,
                        maxLines: 3,
                        decoration: _dialogInputDecoration(
                          'Feedback',
                          Icons.feedback_outlined,
                        ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed:
                        saving ? null : () => Navigator.pop(dialogContext),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(color: _textSecondary),
                    ),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _primary,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: saving
                        ? null
                        : () async {
                            final marks = double.tryParse(
                              marksController.text.trim(),
                            );

                            if (marks == null || marks < 0) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Enter valid marks.'),
                                ),
                              );
                              return;
                            }

                            setDialogState(() {
                              saving = true;
                            });

                            try {
                              // ADMIN REVIEW API
                              await ref
                                  .read(homeworkRepositoryProvider)
                                  .adminReviewSubmission(
                                    submission.id,
                                    marks: marks,
                                    feedback: feedbackController.text.trim(),
                                  );

                              ref.invalidate(
                                adminHomeworkSubmissionsProvider(
                                  assignmentId,
                                ),
                              );

                              ref.invalidate(
                                adminHomeworkAssignmentsProvider,
                              );

                              if (dialogContext.mounted) {
                                Navigator.pop(dialogContext);
                              }

                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Submission reviewed successfully.',
                                    ),
                                  ),
                                );
                              }
                            } catch (error) {
                              setDialogState(() {
                                saving = false;
                              });

                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Review failed: $error'),
                                  ),
                                );
                              }
                            }
                          },
                    child: saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Save Review'),
                  ),
                ],
              );
            },
          );
        },
      );
    } finally {
      marksController.dispose();
      feedbackController.dispose();
    }
  }

  InputDecoration _dialogInputDecoration(
    String label,
    IconData icon,
  ) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: _textSecondary),
      filled: true,
      fillColor: _background,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
          color: _primary,
          width: 1.4,
        ),
      ),
    );
  }
}

