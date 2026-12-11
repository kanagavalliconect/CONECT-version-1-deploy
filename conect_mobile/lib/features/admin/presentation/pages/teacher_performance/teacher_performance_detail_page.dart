import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/teacher_performance_provider.dart';
import '../../../data/models/teacher_performance_models.dart';

class TeacherPerformanceDetailPage extends ConsumerWidget {
  final String teacherId;
  const TeacherPerformanceDetailPage({super.key, required this.teacherId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(teacherPerformanceDetailProvider(teacherId));

    return Scaffold(
      backgroundColor: t.background,
      body: async.when(
        loading: () =>
            Center(child: CircularProgressIndicator(color: t.primary)),
        error: (e, _) =>
            Center(child: Text('$e', style: TextStyle(color: t.danger))),
        data: (p) => SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _header(t, p),
              const SizedBox(height: 16),
              _metricsRow(t, p),
              const SizedBox(height: 20),
              _section(t, 'Workload', [
                _kv(t, 'Classes', '${p.workload.classesCount}'),
                _kv(t, 'Subjects', '${p.workload.subjectsCount}'),
                _kv(t, 'Timetable Periods', '${p.workload.timetablePeriods}'),
              ]),
              if (p.classes.isNotEmpty) ...[
                const SizedBox(height: 12),
                _chips(t, 'Classes', p.classes.map((c) => c.label).toList()),
              ],
              if (p.subjects.isNotEmpty) ...[
                const SizedBox(height: 12),
                _chips(t, 'Subjects', p.subjects),
              ],
              const SizedBox(height: 20),
              Text('Monthly Attendance',
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: t.textPrimary)),
              const SizedBox(height: 10),
              _monthlyTrend(t, p),
              const SizedBox(height: 20),
              Text('Recent Exam Results',
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: t.textPrimary)),
              const SizedBox(height: 10),
              if (p.examResults.isEmpty)
                _emptyCard(t, 'No published exam results yet')
              else
                ...p.examResults.map((e) => _examResultTile(t, e)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(ThemeTokens t, TeacherPerformanceDetailModel p) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: t.primaryGradient,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 32,
            backgroundColor: Colors.white.withOpacity(0.2),
            child: Text(
              p.name.isNotEmpty ? p.name[0].toUpperCase() : '?',
              style: TextStyle(
                  color: t.textOnPrimary,
                  fontWeight: FontWeight.w900,
                  fontSize: 22),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.name,
                    style: TextStyle(
                        color: t.textOnPrimary,
                        fontWeight: FontWeight.w900,
                        fontSize: 18)),
                const SizedBox(height: 2),
                Text(
                  'Emp ${p.employeeNo}'
                  '${p.specialization != null ? ' - ${p.specialization}' : ''}',
                  style: TextStyle(
                      color: t.textOnPrimary.withOpacity(0.85), fontSize: 12),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(p.totalDays == 0 ? '—' : '${p.attendancePercent}%',
                style: TextStyle(
                    color: t.textOnPrimary,
                    fontWeight: FontWeight.w900,
                    fontSize: 14)),
          ),
        ],
      ),
    );
  }

  Widget _metricsRow(ThemeTokens t, p) {
    return Row(
      children: [
        Expanded(
          child: _metricCard(
            t,
            '${p.presentDays + p.lateDays}/${p.totalDays}',
            'Attended Days',
            t.success,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _metricCard(t, '${p.lateDays}', 'Late Arrivals', t.warning),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _metricCard(
            t,
            '${p.workload.classesCount}',
            'Classes',
            t.accent,
          ),
        ),
      ],
    );
  }

  Widget _metricCard(ThemeTokens t, String value, String label, Color color) =>
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: t.border, width: 1.2),
        ),
        child: Column(
          children: [
            Text(value,
                style: TextStyle(
                    fontWeight: FontWeight.w900, fontSize: 16, color: color)),
            Text(label, style: TextStyle(fontSize: 10, color: t.textMuted)),
          ],
        ),
      );

  Widget _section(ThemeTokens t, String title, List<Widget> children) =>
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: t.border, width: 1.2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    color: t.textMuted,
                    letterSpacing: 0.4)),
            const SizedBox(height: 10),
            ...children,
          ],
        ),
      );

  Widget _kv(ThemeTokens t, String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Expanded(
                child: Text(k,
                    style: TextStyle(fontSize: 12, color: t.textMuted))),
            Text(v,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: t.textPrimary)),
          ],
        ),
      );

  Widget _chips(ThemeTokens t, String title, List<String> items) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w800, color: t.textMuted)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: items
              .map((s) => Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: t.accent.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(s,
                        style: TextStyle(
                            color: t.accent,
                            fontSize: 11,
                            fontWeight: FontWeight.w700)),
                  ))
              .toList(),
        ),
      ],
    );
  }

  Widget _monthlyTrend(ThemeTokens t, TeacherPerformanceDetailModel p) {
    if (p.monthlyTrend.isEmpty) return _emptyCard(t, 'No data yet');
    return Column(
      children: p.monthlyTrend.map((m) {
        final color = m.attendancePercent >= 75
            ? t.success
            : m.attendancePercent >= 50
                ? t.warning
                : t.danger;
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              SizedBox(
                width: 60,
                child: Text(_monthLabel(m.month),
                    style: TextStyle(fontSize: 11.5, color: t.textMuted)),
              ),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: LinearProgressIndicator(
                    value: m.attendancePercent / 100,
                    minHeight: 10,
                    backgroundColor: t.border,
                    valueColor: AlwaysStoppedAnimation(color),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 52,
                child: Text(m.totalDays == 0 ? '—' : '${m.attendancePercent}%',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: color)),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _examResultTile(ThemeTokens t, TpExamResult e) {
    final color = e.averagePercent >= 75
        ? t.success
        : e.averagePercent >= 50
            ? t.warning
            : t.danger;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: t.border, width: 1.2),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: color.withOpacity(0.12),
            child: Icon(Icons.assignment_turned_in, size: 16, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.examName,
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                        color: t.textPrimary)),
                Text(
                  '${e.classLabel} | ${e.studentsEvaluated} students',
                  style: TextStyle(fontSize: 11, color: t.textMuted),
                ),
              ],
            ),
          ),
          Text('${e.averagePercent}%',
              style: TextStyle(
                  fontWeight: FontWeight.w900, fontSize: 14, color: color)),
        ],
      ),
    );
  }

  Widget _emptyCard(ThemeTokens t, String text) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: t.border, width: 1.2),
        ),
        child: Center(child: Text(text, style: TextStyle(color: t.textMuted))),
      );

  String _monthLabel(String ym) {
    final parts = ym.split('-');
    if (parts.length != 2) return ym;
    final month = int.tryParse(parts[1]) ?? 1;
    const names = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return '${names[month - 1]} ${parts[0].substring(2)}';
  }
}
