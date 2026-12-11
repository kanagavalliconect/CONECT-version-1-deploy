
import 'package:flutter/material.dart';
import '../../../../../core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/exams_provider.dart';
import '../../../data/models/exam_models.dart';

Color get _examPrimary => AppColors.primary;
Color get _examBackground => AppColors.background;
Color get _examText => AppColors.textPrimary;
Color get _examMuted => AppColors.textMuted;
const Color _examBorder = Color(0xFFE5E7EB);

class ExamReportCardPage extends ConsumerWidget {
  final String examId;
  final String studentProfileId;

  const ExamReportCardPage({
    super.key,
    required this.examId,
    required this.studentProfileId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);

    final params = ReportCardParams(
      examId: examId,
      studentProfileId: studentProfileId,
    );

    final async = ref.watch(reportCardProvider(params));

    return Scaffold(
      backgroundColor: _examBackground,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: _examPrimary,
        foregroundColor: Colors.white,
        title: const Text(
          'Student Report Card',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh report card',
            onPressed: () => ref.invalidate(
              reportCardProvider(params),
            ),
            icon: const Icon(
              Icons.refresh_rounded,
              color: Colors.white,
            ),
          ),
        ],
      ),
      body: async.when(
        loading: () => Center(
          child: CircularProgressIndicator(
            color: _examPrimary,
          ),
        ),
        error: (error, stack) => _errorState(
          t,
          error.toString(),
          () => ref.invalidate(reportCardProvider(params)),
        ),
        data: (report) => RefreshIndicator(
          color: _examPrimary,
          onRefresh: () async {
            ref.invalidate(reportCardProvider(params));
            await ref.read(reportCardProvider(params).future);
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 30),
            child: Column(
              children: [
                _reportCard(t, report),
                const SizedBox(height: 15),
                _bottomNote(t),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _reportCard(ThemeTokens t, ReportCardModel r) {
    final passed = r.result.toUpperCase() == 'PASS';
    final resultColor = passed ? t.success : t.danger;

    final admissionNo = r.admissionNo?.trim() ?? '';
    final rollNo = r.rollNo?.trim() ?? '';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _examBorder, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.035),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _reportHeader(r),

          const SizedBox(height: 20),
          const Divider(color: _examBorder),

          const SizedBox(height: 16),
          _sectionTitle(
            'STUDENT INFORMATION',
            Icons.person_outline_rounded,
          ),
          const SizedBox(height: 13),

          _infoRow(t, 'Student Name', r.studentName),

          if (admissionNo.isNotEmpty)
            _infoRow(t, 'Admission Number', admissionNo),

          if (rollNo.isNotEmpty)
            _infoRow(t, 'Roll Number', rollNo),

          _infoRow(t, 'Class', r.classLabel),

          _infoRow(
            t,
            'Examination',
            '${r.examName} (${r.examCategory.replaceAll('_', ' ')})',
          ),

          _infoRow(
            t,
            'Exam Period',
            '${_formatDate(r.startDate)} - ${_formatDate(r.endDate)}',
          ),

          const SizedBox(height: 20),
          const Divider(color: _examBorder),

          const SizedBox(height: 16),
          _sectionTitle(
            'SUBJECT-WISE PERFORMANCE',
            Icons.menu_book_rounded,
          ),
          const SizedBox(height: 15),

          _subjectsTable(t, r),

          const SizedBox(height: 20),
          const Divider(color: _examBorder),

          const SizedBox(height: 16),
          _sectionTitle(
            'ACADEMIC SUMMARY',
            Icons.analytics_outlined,
          ),
          const SizedBox(height: 14),

          _summaryGrid(t, r),

          const SizedBox(height: 17),
          _resultBanner(passed, resultColor),

          const SizedBox(height: 22),
          const Divider(color: _examBorder),
          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: _signatureArea(t, 'Class Teacher'),
              ),
              const SizedBox(width: 25),
              Expanded(
                child: _signatureArea(t, 'Principal'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _reportHeader(ReportCardModel r) {
    return Column(
      children: [
        Container(
          height: 58,
          width: 58,
          decoration: BoxDecoration(
            color: const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(
            Icons.school_rounded,
            color: _examPrimary,
            size: 31,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'ACADEMIC REPORT CARD',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: _examText,
            fontSize: 18,
            fontWeight: FontWeight.w900,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          r.examName,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: _examPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          r.classLabel,
          style: TextStyle(
            color: _examMuted,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _sectionTitle(
    String title,
    IconData icon,
  ) {
    return Row(
      children: [
        Container(
          height: 32,
          width: 32,
          decoration: BoxDecoration(
            color: const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(
            icon,
            color: _examPrimary,
            size: 18,
          ),
        ),
        const SizedBox(width: 9),
        Text(
          title,
          style: TextStyle(
            color: _examText,
            fontSize: 12,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.7,
          ),
        ),
      ],
    );
  }

  Widget _infoRow(
    ThemeTokens t,
    String label,
    String value,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 125,
            child: Text(
              label,
              style: TextStyle(
                color: _examMuted,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: _examText,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _subjectsTable(ThemeTokens t, ReportCardModel r) {
    if (r.subjects.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: _examBackground,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _examBorder),
        ),
        child: Text(
          'No subject marks available.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: _examMuted,
            fontSize: 12,
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: _examBorder),
        borderRadius: BorderRadius.circular(12),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Column(
          children: [
            Container(
              color: const Color(0xFFF1F5F9),
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 13,
              ),
              child: Row(
                children: [
                  const Expanded(
                    flex: 4,
                    child: _TableHeading('SUBJECT'),
                  ),
                  const Expanded(
                    flex: 2,
                    child: _TableHeading(
                      'MARKS',
                      center: true,
                    ),
                  ),
                  const Expanded(
                    flex: 2,
                    child: _TableHeading(
                      'RESULT',
                      center: true,
                    ),
                  ),
                ],
              ),
            ),
            ...r.subjects.map((subject) {
              final color = subject.percent >= 75
                  ? t.success
                  : subject.percent >= r.passMarks
                      ? _examPrimary
                      : t.danger;

              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 13,
                ),
                decoration: const BoxDecoration(
                  border: Border(
                    top: BorderSide(color: _examBorder),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 4,
                      child: Text(
                        subject.subject,
                        style: TextStyle(
                          color: _examText,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        '${subject.marksObtained.toStringAsFixed(0)}/${subject.maxMarks.toStringAsFixed(0)}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _examText,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${subject.percent.toStringAsFixed(1)}%',
                            style: TextStyle(
                              color: color,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _summaryGrid(ThemeTokens t, ReportCardModel r) {
    final items = [
      _SummaryItem(
        'Obtained Marks',
        r.totalObtained.toStringAsFixed(0),
        _examPrimary,
      ),
      _SummaryItem(
        'Maximum Marks',
        r.totalMax.toStringAsFixed(0),
        _examText,
      ),
      _SummaryItem(
        'Percentage',
        '${r.percent.toStringAsFixed(1)}%',
        _examPrimary,
      ),
      _SummaryItem(
        'Grade',
        r.grade,
        r.result.toUpperCase() == 'PASS'
            ? t.success
            : t.danger,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - 12) / 2;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: items.map((item) {
            return SizedBox(
              width: width,
              child: Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: _examBackground,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _examBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.value,
                      style: TextStyle(
                        color: item.color,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      item.label,
                      style: TextStyle(
                        color: _examMuted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _resultBanner(
    bool passed,
    Color color,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 15,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: color.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            passed
                ? Icons.check_circle_rounded
                : Icons.cancel_rounded,
            color: color,
            size: 22,
          ),
          const SizedBox(width: 9),
          Text(
            passed ? 'PASSED' : 'FAILED',
            style: TextStyle(
              color: color,
              fontSize: 16,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.8,
            ),
          ),
        ],
      ),
    );
  }

  Widget _signatureArea(ThemeTokens t, String label) {
    return Column(
      children: [
        Divider(color: _examMuted),
        const SizedBox(height: 5),
        Text(
          label,
          style: TextStyle(
            color: _examMuted,
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _bottomNote(ThemeTokens t) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.verified_outlined,
          color: _examMuted,
          size: 15,
        ),
        SizedBox(width: 7),
        Flexible(
          child: Text(
            'Generated from the examination records.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _examMuted,
              fontSize: 10.5,
            ),
          ),
        ),
      ],
    );
  }

  Widget _errorState(
    ThemeTokens t,
    String error,
    VoidCallback onRetry,
  ) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_rounded,
              color: t.danger,
              size: 46,
            ),
            const SizedBox(height: 13),
            Text(
              'Unable to load report card',
              style: TextStyle(
                color: _examText,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              error,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _examMuted,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: _examPrimary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }
}

class _TableHeading extends StatelessWidget {
  final String value;
  final bool center;

  const _TableHeading(
    this.value, {
    this.center = false,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      value,
      textAlign: center ? TextAlign.center : TextAlign.start,
      style: TextStyle(
        color: _examMuted,
        fontSize: 9.5,
        fontWeight: FontWeight.w900,
        letterSpacing: 0.5,
      ),
    );
  }
}

class _SummaryItem {
  final String label;
  final String value;
  final Color color;

  const _SummaryItem(
    this.label,
    this.value,
    this.color,
  );
}
