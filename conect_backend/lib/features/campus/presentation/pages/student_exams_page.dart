
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../providers/campus_providers.dart';

class StudentExamsPage extends ConsumerWidget {
  const StudentExamsPage({super.key});

  static const Color maroon = Color(0xFF4C120E);
  static const Color background = Color(0xFFF8F6F5);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final examsAsync = ref.watch(studentExamsProvider);

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: maroon,
        foregroundColor: Colors.white,
        title: const Text(
          'My Examinations',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      body: examsAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: maroon),
        ),
        error: (error, stack) => _ErrorView(
          message: error.toString(),
          onRetry: () => ref.invalidate(studentExamsProvider),
        ),
        data: (exams) {
          if (exams.isEmpty) {
            return const _EmptyView();
          }

          final now = DateTime.now();
          final upcoming = exams
              .where((e) => !e.endDate.isBefore(DateTime(now.year, now.month, now.day)))
              .toList()
            ..sort((a, b) => a.startDate.compareTo(b.startDate));

          final completed = exams
              .where((e) => e.endDate.isBefore(DateTime(now.year, now.month, now.day)))
              .toList()
            ..sort((a, b) => b.startDate.compareTo(a.startDate));

          return RefreshIndicator(
            color: maroon,
            onRefresh: () async {
              ref.invalidate(studentExamsProvider);
              await ref.read(studentExamsProvider.future);
            },
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _SummaryCard(
                  total: exams.length,
                  upcoming: upcoming.length,
                  published: exams.where((e) => e.published).length,
                ),
                const SizedBox(height: 24),
                if (upcoming.isNotEmpty) ...[
                  const _SectionTitle(title: 'Upcoming & Ongoing Exams'),
                  const SizedBox(height: 12),
                  ...upcoming.map(
                    (exam) => _ExamCard(
                      exam: exam,
                      onTap: () => _openDetail(context, exam.id),
                    ),
                  ),
                ],
                if (completed.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  const _SectionTitle(title: 'Previous Examinations'),
                  const SizedBox(height: 12),
                  ...completed.map(
                    (exam) => _ExamCard(
                      exam: exam,
                      onTap: () => _openDetail(context, exam.id),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  void _openDetail(BuildContext context, String examId) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => StudentExamDetailPage(examId: examId),
      ),
    );
  }
}

class StudentExamDetailPage extends ConsumerWidget {
  final String examId;

  const StudentExamDetailPage({
    super.key,
    required this.examId,
  });

  static const Color maroon = Color(0xFF4C120E);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final examAsync = ref.watch(studentExamDetailProvider(examId));

    return Scaffold(
      backgroundColor: const Color(0xFFF8F6F5),
      appBar: AppBar(
        backgroundColor: maroon,
        foregroundColor: Colors.white,
        title: const Text('Exam Details'),
      ),
      body: examAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: maroon),
        ),
        error: (error, stack) => _ErrorView(
          message: error.toString(),
          onRetry: () => ref.invalidate(studentExamDetailProvider(examId)),
        ),
        data: (exam) => RefreshIndicator(
          color: maroon,
          onRefresh: () async {
            ref.invalidate(studentExamDetailProvider(examId));
            await ref.read(studentExamDetailProvider(examId).future);
          },
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: maroon,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      exam.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${exam.category} • ${exam.academicYear}',
                      style: const TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      '${_formatDate(exam.startDate)} - ${_formatDate(exam.endDate)}',
                      style: const TextStyle(color: Colors.white),
                    ),
                    const SizedBox(height: 14),
                    _StatusChip(
                      label: exam.published
                          ? 'Results Published'
                          : 'Results Awaiting Publication',
                      published: exam.published,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              const Text(
                'Subject-wise Examination Details',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              if (exam.subjects.isEmpty)
                const _EmptyView(message: 'No subject details available.')
              else
                ...exam.subjects.map(
                  (subject) => _SubjectCard(
                    subject: subject,
                    published: exam.published,
                  ),
                ),
              const SizedBox(height: 12),
              if (!exam.published)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.orange.shade200),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline, color: Colors.deepOrange),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Your examination details are available. Marks and results will be displayed after the school administration publishes them.',
                          style: TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final int total;
  final int upcoming;
  final int published;

  const _SummaryCard({
    required this.total,
    required this.upcoming,
    required this.published,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF4C120E),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _SummaryItem(label: 'Total Exams', value: total),
          _SummaryItem(label: 'Upcoming', value: upcoming),
          _SummaryItem(label: 'Published', value: published),
        ],
      ),
    );
  }
}

class _SummaryItem extends StatelessWidget {
  final String label;
  final int value;

  const _SummaryItem({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          '$value',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 25,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 11),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;

  const _SectionTitle({required this.title});

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.bold,
        color: Color(0xFF292323),
      ),
    );
  }
}

class _ExamCard extends StatelessWidget {
  final CampusExamModel exam;
  final VoidCallback onTap;

  const _ExamCard({
    required this.exam,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 1,
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.assignment_outlined,
                      color: Color(0xFF4C120E)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      exam.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
              const SizedBox(height: 9),
              Text(
                '${exam.category} • ${exam.academicYear}',
                style: TextStyle(color: Colors.grey.shade700),
              ),
              const SizedBox(height: 9),
              Row(
                children: [
                  const Icon(Icons.calendar_month,
                      size: 16, color: Colors.grey),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${_formatDate(exam.startDate)} - ${_formatDate(exam.endDate)}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  _StatusChip(
                    label: exam.published ? 'Published' : 'Scheduled',
                    published: exam.published,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                '${exam.subjects.length} subjects',
                style: const TextStyle(
                  color: Color(0xFF4C120E),
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SubjectCard extends StatelessWidget {
  final CampusExamSubject subject;
  final bool published;

  const _SubjectCard({
    required this.subject,
    required this.published,
  });

  @override
  Widget build(BuildContext context) {
    final showMarks = published && subject.marksObtained != null;

    return Card(
      color: Colors.white,
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              subject.subjectName,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _MarkInfo(
                  label: 'Maximum Marks',
                  value: _formatNumber(subject.maxMarks),
                ),
                _MarkInfo(
                  label: 'Pass Marks',
                  value: _formatNumber(subject.passMarks),
                ),
              ],
            ),
            if (showMarks) ...[
              const Divider(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _MarkInfo(
                    label: 'Marks Obtained',
                    value: _formatNumber(subject.marksObtained!),
                  ),
                  if (subject.grade != null)
                    _MarkInfo(label: 'Grade', value: subject.grade!),
                ],
              ),
              if (subject.remarks != null &&
                  subject.remarks!.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  'Remarks: ${subject.remarks}',
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ] else if (!published) ...[
              const SizedBox(height: 10),
              Text(
                'Marks not published',
                style: TextStyle(
                  color: Colors.orange.shade800,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MarkInfo extends StatelessWidget {
  final String label;
  final String value;

  const _MarkInfo({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String label;
  final bool published;

  const _StatusChip({
    required this.label,
    required this.published,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: published ? Colors.green.shade50 : Colors.orange.shade50,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: published ? Colors.green.shade800 : Colors.orange.shade800,
        ),
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  final String message;

  const _EmptyView({
    this.message = 'No examinations available yet.',
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 45),
      child: Center(
        child: Column(
          children: [
            Icon(Icons.event_note, size: 48, color: Colors.grey.shade400),
            const SizedBox(height: 12),
            Text(message, style: TextStyle(color: Colors.grey.shade600)),
          ],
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
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 40),
            const SizedBox(height: 10),
            const Text('Unable to load examinations'),
            const SizedBox(height: 6),
            Text(
              message,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 14),
            ElevatedButton(
              onPressed: onRetry,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatDate(DateTime date) {
  return DateFormat('dd MMM yyyy').format(date);
}

String _formatNumber(num value) {
  return value % 1 == 0
      ? value.toInt().toString()
      : value.toString();
}
