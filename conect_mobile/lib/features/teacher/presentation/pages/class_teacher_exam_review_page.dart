import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../teacher_exams/presentation/providers/teacher_exam_providers.dart';
import '../../../shell/presentation/shell_page.dart';

class ClassTeacherExamReviewPage extends ConsumerWidget {
  final String examId;

  const ClassTeacherExamReviewPage({
    super.key,
    required this.examId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviewAsync = ref.watch(classTeacherExamReviewProvider(examId));

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Open navigation menu',
          color: Colors.white,
          icon: const Icon(Icons.menu_rounded, color: Colors.white),
          onPressed: () {
            final shell = ShellPage.shellScaffoldKey.currentState;
            if (shell?.hasDrawer ?? false) shell!.openDrawer();
          },
        ),
        title: const Text('Class Teacher Review'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () =>
                ref.invalidate(classTeacherExamReviewProvider(examId)),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: reviewAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 42, color: Colors.red),
                const SizedBox(height: 12),
                Text(
                  error.toString(),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => ref.invalidate(
                    classTeacherExamReviewProvider(examId),
                  ),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (data) => _ReviewContent(
          examId: examId,
          data: data,
        ),
      ),
    );
  }
}

class _ReviewContent extends ConsumerWidget {
  final String examId;
  final Map<String, dynamic> data;

  const _ReviewContent({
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
      onRefresh: () async {
        ref.invalidate(classTeacherExamReviewProvider(examId));
        await ref.read(classTeacherExamReviewProvider(examId).future);
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    exam['name']?.toString() ?? 'Examination',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Text(exam['classLabel']?.toString() ?? 'Class'),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _summaryChip('Subjects', subjects.length, Colors.blue),
                      _summaryChip('Verified', verified, Colors.green),
                      _summaryChip('Pending', submitted, Colors.orange),
                      _summaryChip('Returned', returned, Colors.red),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Subject Submissions',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 10),
          if (subjects.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(18),
                child: Text('No subjects configured for this examination.'),
              ),
            ),
          ...subjects.map(
            (subject) => _SubjectCard(
              examId: examId,
              subject: subject,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Student Marks Overview',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 10),
          if (students.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(18),
                child: Text('No active students found.'),
              ),
            ),
          ...students.map((student) {
            return _StudentMarksCard(
              student: student,
              subjects: subjects,
            );
          }),
        ],
      ),
    );
  }

  Widget _summaryChip(String label, int count, Color color) {
    return Chip(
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
      label: Text(label),
    );
  }
}

class _SubjectCard extends ConsumerWidget {
  final String examId;
  final Map<String, dynamic> subject;

  const _SubjectCard({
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
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                ),
                _statusBadge(status, color),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Marks entered: ${marks.length}  •  Maximum: ${subject['maxMarks'] ?? '-'}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            if (isSubmitted) ...[
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _returnSubject(
                        context,
                        ref,
                        subjectId,
                      ),
                      icon: const Icon(Icons.undo, color: Colors.red),
                      label: const Text('Return'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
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
              ),
            ] else if (isVerified) ...[
              const Text(
                'This subject has been verified.',
                style: TextStyle(color: Colors.green),
              ),
            ] else if (isReturned) ...[
              const Text(
                'Waiting for the subject teacher to correct and resubmit.',
                style: TextStyle(color: Colors.red),
              ),
            ] else ...[
              const Text('Waiting for subject teacher submission.'),
            ],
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
        title: const Text('Verify Subject'),
        content: Text(
          'Are you sure you want to verify ${subject['subjectName']} marks?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Verify'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    try {
      await ref
          .read(classTeacherReviewRepositoryProvider)
          .classTeacherVerifySubject(
            examId: examId,
            subjectId: subjectId,
          );

      ref.invalidate(classTeacherExamReviewProvider(examId));

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Subject verified successfully')),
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
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = controller.text.trim();
              if (value.isEmpty) return;
              Navigator.pop(dialogContext, value);
            },
            child: const Text('Return to Teacher'),
          ),
        ],
      ),
    );

    controller.dispose();

    if (reason == null || reason.trim().isEmpty || !context.mounted) {
      return;
    }

    try {
      await ref
          .read(classTeacherReviewRepositoryProvider)
          .classTeacherReturnSubject(
            examId: examId,
            subjectId: subjectId,
            reason: reason.trim(),
          );

      ref.invalidate(classTeacherExamReviewProvider(examId));

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Subject returned to teacher')),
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

  Widget _statusBadge(String status, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.replaceAll('_', ' '),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 11,
        ),
      ),
    );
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

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ExpansionTile(
        title: Text(
          student['name']?.toString() ?? 'Student',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          'Roll No: ${student['rollNo'] ?? '-'}  •  Admission No: ${student['admissionNo'] ?? '-'}',
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: Column(
              children: subjects.map((subject) {
                final marks = (subject['marks'] as List? ?? [])
                    .cast<Map>()
                    .where((mark) =>
                        mark['studentProfileId']?.toString() == studentId)
                    .toList();

                final obtained =
                    marks.isEmpty ? null : marks.first['marksObtained'];

                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(subject['subjectName']?.toString() ?? ''),
                  trailing: Text(
                    obtained == null
                        ? 'Not entered'
                        : '$obtained / ${subject['maxMarks'] ?? '-'}',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: obtained == null ? Colors.red : null,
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
