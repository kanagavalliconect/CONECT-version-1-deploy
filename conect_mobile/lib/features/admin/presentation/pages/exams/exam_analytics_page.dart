
import 'package:flutter/material.dart';
import '../../../../../core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/exams_provider.dart';

Color get _examPrimary => AppColors.primary;
Color get _examBackground => AppColors.background;
Color get _examText => AppColors.textPrimary;
Color get _examMuted => AppColors.textMuted;
const Color _examBorder = Color(0xFFE5E7EB);

class ExamAnalyticsPage extends ConsumerWidget {
  final String examId;

  const ExamAnalyticsPage({
    super.key,
    required this.examId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(examAnalyticsProvider(examId));

    return Scaffold(
      backgroundColor: _examBackground,
      appBar: AppBar(
        backgroundColor: _examPrimary,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Exam Analytics',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 19,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh analytics',
            onPressed: () => ref.invalidate(
              examAnalyticsProvider(examId),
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
          () => ref.invalidate(examAnalyticsProvider(examId)),
        ),
        data: (a) {
          final subjects = a.subjectAverages;

          final sortedSubjects = [...subjects]
            ..sort(
              (x, y) => y.averagePercent.compareTo(x.averagePercent),
            );

          final highest =
              sortedSubjects.isEmpty ? null : sortedSubjects.first;

          final lowest =
              sortedSubjects.isEmpty ? null : sortedSubjects.last;

          return RefreshIndicator(
            color: _examPrimary,
            onRefresh: () async {
              ref.invalidate(examAnalyticsProvider(examId));
              await ref.read(examAnalyticsProvider(examId).future);
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 35),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _overviewCard(
                    a.examName,
                    a.classLabel,
                  ),

                  const SizedBox(height: 24),

                  _sectionHeading(
                    t,
                    'Performance Overview',
                    'Overall examination statistics',
                    Icons.analytics_outlined,
                  ),

                  const SizedBox(height: 13),

                  _statisticsGrid(
                    t,
                    totalStudents: a.totalStudents,
                    average: a.averagePercent.toDouble(),
                    passRate: a.passPercent.toDouble(),
                  ),

                  const SizedBox(height: 25),

                  _sectionHeading(
                    t,
                    'Overall Performance',
                    'Average score and pass percentage',
                    Icons.insights_rounded,
                  ),

                  const SizedBox(height: 13),

                  _performanceCard(
                    t,
                    average: a.averagePercent,
                    passRate: a.passPercent,
                  ),

                  const SizedBox(height: 25),

                  _sectionHeading(
                    t,
                    'Grade Distribution',
                    'Student count by grade',
                    Icons.bar_chart_rounded,
                  ),

                  const SizedBox(height: 13),

                  _gradeDistribution(
                    t,
                    a.gradeDistribution,
                  ),

                  const SizedBox(height: 25),

                  _sectionHeading(
                    t,
                    'Subject Performance',
                    'Average marks by subject',
                    Icons.menu_book_rounded,
                  ),

                  const SizedBox(height: 13),

                  if (subjects.isEmpty)
                    _emptyCard(
                      t,
                      'No subject analytics available',
                      'Subject performance will appear here when marks are available.',
                    )
                  else ...[
                    _subjectHighlights(
                      t,
                      highest: highest!,
                      lowest: lowest!,
                    ),
                    const SizedBox(height: 13),
                    _subjectPerformance(
                      t,
                      sortedSubjects,
                    ),
                  ],

                  const SizedBox(height: 20),

                  _footerNote(t),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _overviewCard(
    String examName,
    String classLabel,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(21),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: _examPrimary.withValues(alpha: 0.16),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'EXAMINATION REPORT',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 10,
                    letterSpacing: 1.3,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  examName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 7),
                Row(
                  children: [
                    const Icon(
                      Icons.groups_rounded,
                      size: 16,
                      color: Colors.white70,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        classLabel,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            height: 60,
            width: 60,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(17),
            ),
            child: const Icon(
              Icons.insert_chart_rounded,
              color: Colors.white,
              size: 33,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeading(
    ThemeTokens t,
    String title,
    String subtitle,
    IconData icon,
  ) {
    return Row(
      children: [
        Container(
          height: 38,
          width: 38,
          decoration: BoxDecoration(
            color: const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(
            icon,
            color: _examPrimary,
            size: 20,
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: _examText,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: TextStyle(
                  color: _examMuted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _statisticsGrid(
    ThemeTokens t, {
    required int totalStudents,
    required num average,
    required num passRate,
  }) {
    final items = [
      _StatItem(
        'Total Students',
        '$totalStudents',
        Icons.people_alt_outlined,
        _examPrimary,
      ),
      _StatItem(
        'Class Average',
        '${average.toStringAsFixed(1)}%',
        Icons.show_chart_rounded,
        _examPrimary,
      ),
      _StatItem(
        'Pass Rate',
        '${passRate.toStringAsFixed(1)}%',
        Icons.verified_outlined,
        t.success,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 430;

        final width = compact
            ? (constraints.maxWidth - 12) / 2
            : (constraints.maxWidth - 24) / 3;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: items.map((item) {
            return SizedBox(
              width: width,
              child: _statCard(t, item),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _statCard(ThemeTokens t, _StatItem item) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _examBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 36,
            width: 36,
            decoration: BoxDecoration(
              color: item.color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              item.icon,
              color: item.color,
              size: 20,
            ),
          ),
          const SizedBox(height: 13),
          Text(
            item.value,
            style: TextStyle(
              color: item.color,
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            item.label,
            style: TextStyle(
              color: _examMuted,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _performanceCard(
    ThemeTokens t, {
    required num average,
    required num passRate,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: _examBorder),
      ),
      child: Column(
        children: [
          _performanceIndicator(
            t,
            title: 'Average Score',
            value: average,
            color: _examPrimary,
            icon: Icons.trending_up_rounded,
          ),
          const SizedBox(height: 22),
          _performanceIndicator(
            t,
            title: 'Pass Percentage',
            value: passRate,
            color: t.success,
            icon: Icons.check_circle_outline_rounded,
          ),
        ],
      ),
    );
  }

  Widget _performanceIndicator(
    ThemeTokens t, {
    required String title,
    required num value,
    required Color color,
    required IconData icon,
  }) {
    final progress = (value.toDouble() / 100)
        .clamp(0.0, 1.0)
        .toDouble();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: color, size: 19),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: _examText,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              '${value.toStringAsFixed(1)}%',
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w900,
                fontSize: 15,
              ),
            ),
          ],
        ),
        const SizedBox(height: 11),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 10,
            backgroundColor: _examBorder,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ],
    );
  }

  Widget _gradeDistribution(
    ThemeTokens t,
    Map<String, int> distribution,
  ) {
    final total = distribution.values.fold<int>(
      0,
      (sum, value) => sum + value,
    );

    if (total == 0) {
      return _emptyCard(
        t,
        'No grade data available',
        'Grade distribution will appear after marks are evaluated.',
      );
    }

    final grades = distribution.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));

    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: _examBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Grade Breakdown',
                style: TextStyle(
                  color: _examText,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              Text(
                '$total students',
                style: TextStyle(
                  color: _examMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          ...grades.map((entry) {
            final percentage = entry.value / total * 100;
            final color = _gradeColor(t, entry.key);

            return Padding(
              padding: const EdgeInsets.only(bottom: 13),
              child: Row(
                children: [
                  Container(
                    height: 30,
                    width: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      entry.key,
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: LinearProgressIndicator(
                        value: percentage / 100,
                        minHeight: 9,
                        backgroundColor: _examBorder,
                        valueColor: AlwaysStoppedAnimation(color),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 76,
                    child: Text(
                      '${entry.value} (${percentage.toStringAsFixed(1)}%)',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: _examText,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Color _gradeColor(ThemeTokens t, String grade) {
    return switch (grade.toUpperCase()) {
      'A' || 'A+' || 'O' => t.success,
      'B' || 'B+' => t.accent,
      'C' || 'C+' => _examPrimary,
      'D' => t.warning,
      _ => t.danger,
    };
  }

  Widget _subjectHighlights(
    ThemeTokens t, {
    required dynamic highest,
    required dynamic lowest,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 390;

        final cards = [
          _HighlightItem(
            'Highest Average',
            highest.subject,
            highest.averagePercent,
            Icons.emoji_events_rounded,
            t.success,
          ),
          _HighlightItem(
            'Lowest Average',
            lowest.subject,
            lowest.averagePercent,
            Icons.trending_down_rounded,
            t.warning,
          ),
        ];

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: cards.map((item) {
            return SizedBox(
              width: compact
                  ? constraints.maxWidth
                  : (constraints.maxWidth - 12) / 2,
              child: _highlightCard(t, item),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _highlightCard(ThemeTokens t, _HighlightItem item) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: _examBorder),
      ),
      child: Row(
        children: [
          Container(
            height: 38,
            width: 38,
            decoration: BoxDecoration(
              color: item.color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              item.icon,
              color: item.color,
              size: 20,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: TextStyle(
                    color: _examMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  item.subject,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _examText,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${item.value.toStringAsFixed(1)}%',
                  style: TextStyle(
                    color: item.color,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _subjectPerformance(
    ThemeTokens t,
    List<dynamic> subjects,
  ) {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: _examBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Subject-wise Comparison',
            style: TextStyle(
              color: _examText,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 17),
          ...subjects.map((subject) {
            final value = subject.averagePercent;
            final progress = (value / 100)
                .clamp(0.0, 1.0)
                .toDouble();

            final color = value >= 75
                ? t.success
                : value >= 50
                    ? t.warning
                    : t.danger;

            return Padding(
              padding: const EdgeInsets.only(bottom: 17),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          subject.subject,
                          style: TextStyle(
                            color: _examText,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        '${value.toStringAsFixed(1)}%',
                        style: TextStyle(
                          color: color,
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 9,
                      backgroundColor: _examBorder,
                      valueColor: AlwaysStoppedAnimation(color),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _emptyCard(
    ThemeTokens t,
    String title,
    String description,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _examBorder),
      ),
      child: Column(
        children: [
          Icon(
            Icons.bar_chart_rounded,
            size: 34,
            color: _examMuted,
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: TextStyle(
              color: _examText,
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            description,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _examMuted,
              fontSize: 11,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _footerNote(ThemeTokens t) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _examBorder),
      ),
      child: Row(
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: _examMuted,
            size: 18,
          ),
          SizedBox(width: 9),
          Expanded(
            child: Text(
              'Analytics are based on the examination data currently available.',
              style: TextStyle(
                color: _examMuted,
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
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
              size: 48,
            ),
            const SizedBox(height: 15),
            Text(
              'Unable to load analytics',
              style: TextStyle(
                color: _examText,
                fontSize: 17,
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
            const SizedBox(height: 17),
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
}

class _StatItem {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatItem(
    this.label,
    this.value,
    this.icon,
    this.color,
  );
}

class _HighlightItem {
  final String title;
  final String subject;
  final num value;
  final IconData icon;
  final Color color;

  const _HighlightItem(
    this.title,
    this.subject,
    this.value,
    this.icon,
    this.color,
  );
}
