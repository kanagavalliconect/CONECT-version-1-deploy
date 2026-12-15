
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../shell/presentation/shell_page.dart';

import '../providers/campus_providers.dart';

class StudentExamsPage extends ConsumerWidget {
  const StudentExamsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final examsAsync = ref.watch(studentExamsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: const Color(0xFF0F172A),
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
        leading: IconButton(
          tooltip: 'Open navigation menu',
          icon: const Icon(Icons.menu_rounded, color: Colors.white),
          onPressed: () {
            final shell = ShellPage.shellScaffoldKey.currentState;
            if (shell?.hasDrawer ?? false) shell!.openDrawer();
          },
        ),
        title: const Text(
          'My Examinations',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: examsAsync.when(
        loading: () => Center(
          child: CircularProgressIndicator(
            color: AppColors.primary,
          ),
        ),
        error: (error, stack) => _ErrorView(
          message: error.toString(),
          onRetry: () => ref.invalidate(studentExamsProvider),
        ),
        data: (exams) {
          final now = DateTime.now();

          final upcoming = exams
              .where((e) => e.endDate.isAfter(now))
              .toList()
            ..sort((a, b) => a.startDate.compareTo(b.startDate));

          final previous = exams
              .where((e) => !e.endDate.isAfter(now))
              .toList()
            ..sort((a, b) => b.startDate.compareTo(a.startDate));

          final published = exams.where((e) => e.published).length;

          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () => ref.refresh(studentExamsProvider.future),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _SummaryCard(
                  total: exams.length,
                  upcoming: upcoming.length,
                  published: published,
                ),
                const SizedBox(height: 24),

                _sectionTitle('UPCOMING & ONGOING'),
                const SizedBox(height: 12),

                if (upcoming.isEmpty)
                  const _EmptyView(
                    icon: Icons.event_available_rounded,
                    title: 'No upcoming examinations',
                    subtitle: 'Your upcoming exam schedules will appear here.',
                  )
                else
                  ...upcoming.map(
                    (exam) => _ExamCard(
                      exam: exam,
                      onTap: () => _openDetails(context, exam.id),
                    ),
                  ),

                const SizedBox(height: 24),

                _sectionTitle('PREVIOUS EXAMINATIONS'),
                const SizedBox(height: 12),

                if (previous.isEmpty)
                  const _EmptyView(
                    icon: Icons.history_rounded,
                    title: 'No previous examinations',
                    subtitle: 'Completed examinations will appear here.',
                  )
                else
                  ...previous.map(
                    (exam) => _ExamCard(
                      exam: exam,
                      onTap: () => _openDetails(context, exam.id),
                    ),
                  ),

                const SizedBox(height: 30),
              ],
            ),
          );
        },
      ),
    );
  }

  void _openDetails(BuildContext context, String examId) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ExamDetailSheet(examId: examId),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 12,
        letterSpacing: 1.1,
        fontWeight: FontWeight.w900,
        color: AppColors.textMuted,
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
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'EXAM OVERVIEW',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              _summaryItem('Total Exams', total),
              _summaryItem('Upcoming', upcoming),
              _summaryItem('Results Out', published),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summaryItem(String label, int value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$value',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 27,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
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
    final now = DateTime.now();
    final isOngoing =
        !now.isBefore(exam.startDate) && !now.isAfter(exam.endDate);

    final status = isOngoing
        ? 'ONGOING'
        : exam.endDate.isBefore(now)
            ? 'COMPLETED'
            : 'UPCOMING';

    final statusColor = isOngoing
        ? Colors.orange
        : status == 'COMPLETED'
            ? Colors.blueGrey
            : Colors.green;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFECECF0)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.menu_book_rounded,
                      color: AppColors.primary,
                      size: 23,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          exam.name,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          exam.category.isEmpty
                              ? 'Examination'
                              : exam.category,
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: Colors.grey,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Icon(
                    Icons.calendar_month_rounded,
                    size: 16,
                    color: Colors.grey,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      '${DateFormat('dd MMM yyyy').format(exam.startDate)} - '
                      '${DateFormat('dd MMM yyyy').format(exam.endDate)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _StatusChip(
                    label: status,
                    color: statusColor,
                  ),
                  _StatusChip(
                    label: exam.published
                        ? 'RESULT PUBLISHED'
                        : 'RESULT PENDING',
                    color: exam.published ? Colors.green : Colors.orange,
                  ),
                  _StatusChip(
                    label: '${exam.subjects.length} Subjects',
                    color: Colors.blue,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String label;
  final Color color;

  const _StatusChip({
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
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
          fontSize: 9,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _ExamDetailSheet extends ConsumerWidget {
  final String examId;

  const _ExamDetailSheet({
    required this.examId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(studentExamDetailProvider(examId));

    return Container(
      height: MediaQuery.of(context).size.height * 0.82,
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade400,
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Examination Details',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          Expanded(
            child: detailAsync.when(
              loading: () => Center(
                child: CircularProgressIndicator(
                  color: AppColors.primary,
                ),
              ),
              error: (error, stack) => _ErrorView(
                message: error.toString(),
                onRetry: () =>
                    ref.invalidate(studentExamDetailProvider(examId)),
              ),
              data: (exam) => _ExamDetailContent(exam: exam),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExamDetailContent extends StatelessWidget {
  final CampusExamModel exam;

  const _ExamDetailContent({
    required this.exam,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                exam.name,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${exam.category} • ${exam.academicYear}',
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 16),
              _whiteInfo(
                Icons.calendar_month_rounded,
                '${DateFormat('dd MMM yyyy').format(exam.startDate)} - '
                '${DateFormat('dd MMM yyyy').format(exam.endDate)}',
              ),
              const SizedBox(height: 8),
              _whiteInfo(
                Icons.verified_rounded,
                exam.published
                    ? 'Results published'
                    : 'Results not published yet',
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Text(
          'SUBJECT-WISE DETAILS',
          style: TextStyle(
            fontSize: 12,
            letterSpacing: 1,
            fontWeight: FontWeight.w900,
            color: AppColors.textMuted,
          ),
        ),
        const SizedBox(height: 12),

        if (exam.subjects.isEmpty)
          const _EmptyView(
            icon: Icons.menu_book_rounded,
            title: 'No subjects available',
            subtitle: 'Subject details have not been added.',
          )
        else
          ...exam.subjects.map(
            (subject) => _SubjectCard(
              subject: subject,
              published: exam.published,
            ),
          ),

        if (!exam.published) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: Colors.orange.withOpacity(0.08),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  color: Colors.orange,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Your marks and grades will be available here after the institution publishes the results.',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: Color(0xFF76501C),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _whiteInfo(IconData icon, String value) {
    return Row(
      children: [
        Icon(icon, color: Colors.white70, size: 16),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
            ),
          ),
        ),
      ],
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
    final showMarks =
        published && subject.marksObtained != null;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFECECF0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            subject.subjectName,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _markInfo(
                  'Maximum Marks',
                  _formatMarks(subject.maxMarks),
                ),
              ),
              Expanded(
                child: _markInfo(
                  'Pass Marks',
                  _formatMarks(subject.passMarks),
                ),
              ),
            ],
          ),
          if (showMarks) ...[
            const Divider(height: 24),
            Row(
              children: [
                Expanded(
                  child: _markInfo(
                    'Marks Obtained',
                    _formatMarks(subject.marksObtained!),
                  ),
                ),
                Expanded(
                  child: _markInfo(
                    'Grade',
                    subject.grade ?? '-',
                  ),
                ),
              ],
            ),
            if (subject.remarks != null &&
                subject.remarks!.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'Remarks: ${subject.remarks}',
                style: const TextStyle(
                  color: Colors.grey,
                  fontSize: 12,
                ),
              ),
            ],
          ] else if (published) ...[
            const SizedBox(height: 10),
            const Text(
              'Marks not yet available',
              style: TextStyle(
                color: Colors.orange,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _markInfo(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.grey,
            fontSize: 10,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          value,
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  String _formatMarks(double value) {
    return value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toStringAsFixed(1);
  }
}

class _EmptyView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _EmptyView({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 28,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFECECF0)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 35, color: Colors.grey),
          const SizedBox(height: 10),
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.grey,
              fontSize: 12,
            ),
          ),
        ],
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
            const Icon(
              Icons.cloud_off_rounded,
              size: 42,
              color: Colors.redAccent,
            ),
            const SizedBox(height: 12),
            const Text(
              'Unable to load examinations',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.grey,
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
