import 'package:flutter/material.dart';
import '../../../../../core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../providers/admin_exam_review_provider.dart';

Color get _examPrimary => AppColors.primary;
Color get _examBackground => AppColors.background;
Color get _examText => AppColors.textPrimary;
Color get _examMuted => AppColors.textMuted;
const Color _examBorder = Color(0xFFE5E7EB);

const RoundedRectangleBorder _reviewCardShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(14)),
  side: BorderSide(color: _examBorder),
);

class AdminClassExamReviewPage extends ConsumerWidget {
  const AdminClassExamReviewPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final examsAsync = ref.watch(adminExamReviewExamsProvider);

    return ColoredBox(
      color: _examBackground,
      child: examsAsync.when(
        loading: () => Center(
          child: CircularProgressIndicator(color: _examPrimary),
        ),
        error: (error, stack) => _ErrorView(
          message: error.toString(),
          onRetry: () => ref.invalidate(adminExamReviewExamsProvider),
        ),
        data: (exams) {
          if (exams.isEmpty) {
            return Center(
              child: Text(
                'No examinations available.',
                style: TextStyle(color: _examMuted),
              ),
            );
          }

          return RefreshIndicator(
            color: _examPrimary,
            onRefresh: () async {
              ref.invalidate(adminExamReviewExamsProvider);
              await ref.read(adminExamReviewExamsProvider.future);
            },
            child: Scrollbar(
              thumbVisibility: true,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                Text(
                  'Examinations',
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                    color: _examText,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Review marks submitted by subject teachers.',
                  style: TextStyle(
                    color: _examMuted,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 18),
                ...exams.map(
                  (exam) => Card(
                    color: Colors.white,
                    elevation: 0,
                    shape: _reviewCardShape,
                    margin: const EdgeInsets.only(bottom: 12),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(16),
                      leading: CircleAvatar(
                        backgroundColor: Color(0xFFF1F5F9),
                        child: Icon(
                          Icons.assignment_outlined,
                          color: _examPrimary,
                        ),
                      ),
                      title: Text(
                        exam.name,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: _examText,
                        ),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Class: ${exam.classLabel}',
                              style: TextStyle(color: _examMuted),
                            ),
                            Text(
                              'Category: ${exam.category}',
                              style: TextStyle(color: _examMuted),
                            ),
                            Text(
                              'Dates: ${_formatDate(exam.startDate)} - '
                              '${_formatDate(exam.endDate)}',
                              style: TextStyle(color: _examMuted),
                            ),
                            const SizedBox(height: 8),
                            _StatusBadge(
                              label: exam.published
                                  ? 'Published'
                                  : 'Not Published',
                              color:
                                  exam.published ? Colors.green : Colors.orange,
                            ),
                          ],
                        ),
                      ),
                      trailing: Icon(
                        Icons.chevron_right,
                        color: _examPrimary,
                      ),
                      onTap: () =>
                          context.push('/admin/exam-review/${exam.id}'),
                    ),
                  ),
                ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  static String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }
}

class AdminExamReviewDetailPage extends ConsumerWidget {
  final String examId;

  const AdminExamReviewDetailPage({
    super.key,
    required this.examId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviewAsync = ref.watch(adminExamReviewProvider(examId));

    return ColoredBox(
      color: _examBackground,
      child: reviewAsync.when(
        loading: () => Center(
          child: CircularProgressIndicator(color: _examPrimary),
        ),
        error: (error, stack) => _ErrorView(
          message: error.toString(),
          onRetry: () => ref.invalidate(adminExamReviewProvider(examId)),
        ),
        data: (data) => _AdminReviewContent(
          examId: examId,
          data: data,
        ),
      ),
    );
  }
}

class _AdminReviewContent extends ConsumerWidget {
  final String examId;
  final Map<String, dynamic> data;

  const _AdminReviewContent({
    required this.examId,
    required this.data,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exam = Map<String, dynamic>.from(data['exam'] ?? {});

    final subjects = (data['subjects'] as List? ?? [])
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    final students = (data['students'] as List? ?? [])
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    final verified = subjects.where((s) => s['status'] == 'VERIFIED').length;
    final submitted = subjects.where((s) => s['status'] == 'SUBMITTED').length;
    final returned = subjects.where((s) => s['status'] == 'RETURNED').length;

    return RefreshIndicator(
      color: _examPrimary,
      onRefresh: () async {
        ref.invalidate(adminExamReviewProvider(examId));
        await ref.read(adminExamReviewProvider(examId).future);
      },
      child: Scrollbar(
        thumbVisibility: true,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
          Card(
            color: Colors.white,
            elevation: 0,
            shape: _reviewCardShape,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    exam['name']?.toString() ?? 'Examination',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: _examText,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    exam['classLabel']?.toString() ?? 'Class',
                    style: TextStyle(color: _examMuted),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _SummaryChip(
                        label: 'Subjects',
                        count: subjects.length,
                        color: Colors.blue,
                      ),
                      _SummaryChip(
                        label: 'Verified',
                        count: verified,
                        color: Colors.green,
                      ),
                      _SummaryChip(
                        label: 'Pending',
                        count: submitted,
                        color: Colors.orange,
                      ),
                      _SummaryChip(
                        label: 'Returned',
                        count: returned,
                        color: Colors.red,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          Text(
            'Subject Submissions',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: _examText,
            ),
          ),
          const SizedBox(height: 10),
          if (subjects.isEmpty)
            const Card(
              color: Colors.white,
              elevation: 0,
              shape: _reviewCardShape,
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('No subjects configured.'),
              ),
            ),
          ...subjects.map(
            (subject) => _AdminSubjectCard(
              examId: examId,
              subject: subject,
            ),
          ),
          const SizedBox(height: 22),
          Text(
            'Student Marks Overview',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: _examText,
            ),
          ),
          const SizedBox(height: 10),
          if (students.isEmpty)
            const Card(
              color: Colors.white,
              elevation: 0,
              shape: _reviewCardShape,
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('No active students found.'),
              ),
            ),
          ...students.map(
            (student) => _StudentMarksCard(
              student: student,
              subjects: subjects,
            ),
          ),
          ],
        ),
      ),
    );
  }
}

class _AdminSubjectCard extends ConsumerWidget {
  final String examId;
  final Map<String, dynamic> subject;

  const _AdminSubjectCard({
    required this.examId,
    required this.subject,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subjectId = subject['id']?.toString() ?? '';
    final name = subject['subjectName']?.toString() ?? 'Subject';
    final status = subject['status']?.toString() ?? 'DRAFT';
    final marks = subject['marks'] as List? ?? [];

    final isSubmitted = status == 'SUBMITTED';
    final isVerified = status == 'VERIFIED';
    final isReturned = status == 'RETURNED';

    final color = isVerified
        ? Colors.green
        : isSubmitted
            ? Colors.orange
            : isReturned
                ? Colors.red
                : Colors.grey;

    return Card(
      color: Colors.white,
      elevation: 0,
      shape: _reviewCardShape,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    name,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: _examText,
                    ),
                  ),
                ),
                _StatusBadge(label: status, color: color),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Teacher: ${subject['teacher']?['name'] ?? 'Not assigned'}',
              style: TextStyle(color: _examMuted),
            ),
            const SizedBox(height: 4),
            Text(
              'Marks entered: ${marks.length} / Maximum: '
              '${subject['maxMarks'] ?? '-'}',
              style: TextStyle(color: _examMuted),
            ),
            const SizedBox(height: 14),
            if (isSubmitted)
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: _examPrimary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () => _returnSubject(
                        context,
                        ref,
                        subjectId,
                      ),
                      icon: const Icon(Icons.undo),
                      label: const Text('Return'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: _examPrimary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () => _verifySubject(
                        context,
                        ref,
                        subjectId,
                      ),
                      icon: const Icon(Icons.verified_outlined),
                      label: const Text('Verify'),
                    ),
                  ),
                ],
              )
            else if (isVerified)
              const Row(
                children: [
                  Icon(Icons.check_circle, color: Colors.green, size: 18),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Subject marks verified successfully.',
                      style: TextStyle(color: Colors.green),
                    ),
                  ),
                ],
              )
            else if (isReturned)
              const Row(
                children: [
                  Icon(Icons.info_outline, color: Colors.red, size: 18),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Returned to the subject teacher for correction.',
                      style: TextStyle(color: Colors.red),
                    ),
                  ),
                ],
              )
            else
              Text(
                'Waiting for subject teacher submission.',
                style: TextStyle(color: _examMuted),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _verifySubject(
    BuildContext context,
    WidgetRef ref,
    String subjectId,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Verify Subject Marks'),
        content: Text(
          'Verify ${subject['subjectName'] ?? 'this subject'} marks?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(
              'Cancel',
              style: TextStyle(color: _examMuted),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _examPrimary,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Verify'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(adminExamReviewRepositoryProvider).adminVerifyExamSubject(
            examId: examId,
            subjectId: subjectId,
          );

      ref.invalidate(adminExamReviewProvider(examId));

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Subject verified successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Verification failed: $e')),
        );
      }
    }
  }

  Future<void> _returnSubject(
    BuildContext context,
    WidgetRef ref,
    String subjectId,
  ) async {
    final controller = TextEditingController();

    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Return Subject Marks'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Reason for return',
            hintText: 'Explain what needs correction',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              'Cancel',
              style: TextStyle(color: _examMuted),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _examPrimary,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              final value = controller.text.trim();
              if (value.isNotEmpty) {
                Navigator.pop(dialogContext, value);
              }
            },
            child: const Text('Return to Teacher'),
          ),
        ],
      ),
    );

    controller.dispose();

    if (reason == null || reason.trim().isEmpty || !context.mounted) return;

    try {
      await ref.read(adminExamReviewRepositoryProvider).adminReturnExamSubject(
            examId: examId,
            subjectId: subjectId,
            reason: reason.trim(),
          );

      ref.invalidate(adminExamReviewProvider(examId));

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Subject returned to teacher'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to return subject: $e')),
        );
      }
    }
  }
}

class _StudentMarksCard extends StatelessWidget {
  final Map<String, dynamic> student;
  final List<Map<String, dynamic>> subjects;

  const _StudentMarksCard({
    required this.student,
    required this.subjects,
  });

  @override
  Widget build(BuildContext context) {
    final studentId = student['studentProfileId']?.toString();
    final rollNo = student['rollNo']?.toString();
    final admissionNo = student['admissionNo']?.toString();

    final studentIdentifiers = [
      if (rollNo != null && rollNo.trim().isNotEmpty) 'Roll No: $rollNo',
      if (admissionNo != null && admissionNo.trim().isNotEmpty)
        'Admission No: $admissionNo',
    ];

    return Card(
      color: Colors.white,
      elevation: 0,
      shape: _reviewCardShape,
      margin: const EdgeInsets.only(bottom: 10),
      child: ExpansionTile(
        iconColor: _examPrimary,
        collapsedIconColor: _examMuted,
        title: Text(
          student['name']?.toString() ?? 'Student',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: _examText,
          ),
        ),
        subtitle: studentIdentifiers.isEmpty
            ? null
            : Text(
                studentIdentifiers.join('  •  '),
                style: TextStyle(
                  color: _examMuted,
                  fontSize: 12,
                ),
              ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: Column(
              children: subjects.map((subject) {
                final marks = (subject['marks'] as List? ?? [])
                    .whereType<Map>()
                    .where(
                      (mark) =>
                          mark['studentProfileId']?.toString() == studentId,
                    )
                    .toList();

                final obtained =
                    marks.isEmpty ? null : marks.first['marksObtained'];

                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    subject['subjectName']?.toString() ?? '',
                    style: TextStyle(color: _examText),
                  ),
                  trailing: Text(
                    obtained == null
                        ? 'Not entered'
                        : '$obtained / ${subject['maxMarks'] ?? '-'}',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: obtained == null ? Colors.red : _examPrimary,
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  final String label;
  final int count;
  final Color color;

  const _SummaryChip({
    required this.label,
    required this.count,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Chip(
      backgroundColor: color.withOpacity(0.08),
      side: BorderSide(color: color.withOpacity(0.2)),
      avatar: CircleAvatar(
        backgroundColor: color.withOpacity(0.15),
        child: Text(
          '$count',
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      label: Text(
        label,
        style: TextStyle(
          color: _examText,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _StatusBadge({
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label.replaceAll('_', ' '),
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorView({
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline,
              size: 42,
              color: Colors.red,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: _examMuted),
            ),
            const SizedBox(height: 12),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _examPrimary,
                foregroundColor: Colors.white,
              ),
              onPressed: onRetry,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
