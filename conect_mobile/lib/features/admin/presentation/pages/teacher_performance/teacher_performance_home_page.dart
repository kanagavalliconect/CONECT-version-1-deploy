import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/teacher_performance_provider.dart';
import '../../../data/models/teacher_performance_models.dart';

class TeacherPerformanceHomePage extends ConsumerWidget {
  const TeacherPerformanceHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(teacherPerformanceDashboardProvider);

    return Scaffold(
      backgroundColor: t.background,
      body: RefreshIndicator(
        color: t.primary,
        onRefresh: () async =>
            ref.invalidate(teacherPerformanceDashboardProvider),
        child: async.when(
          loading: () =>
              Center(child: CircularProgressIndicator(color: t.primary)),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error_outline, size: 48, color: t.danger),
                  const SizedBox(height: 12),
                  Text('Failed to load performance data',
                      style: TextStyle(
                          fontWeight: FontWeight.w800, color: t.textPrimary)),
                  const SizedBox(height: 6),
                  Text('$e',
                      style: TextStyle(fontSize: 12, color: t.textMuted)),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () =>
                        ref.invalidate(teacherPerformanceDashboardProvider),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
          data: (d) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _schoolStats(t, d),
                const SizedBox(height: 20),
                _toolsRow(t, context),
                const SizedBox(height: 20),
                _sectionHeader(t, 'Teacher Performance · Last 90 Days'),
                const SizedBox(height: 10),
                if (d.stats.isEmpty)
                  _emptyCard(t, 'No teachers yet')
                else
                  ...d.stats
                      .map((p) => _performerTile(t, context, p, t.primary)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _schoolStats(ThemeTokens t, d) {
    return Row(
      children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: t.border, width: 1.2),
            ),
            child: Column(
              children: [
                Text(d.totalAttendanceDays == 0
                    ? '—'
                    : '${d.schoolAverageAttendance}%',
                    style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        color: d.schoolAverageAttendance >= 75
                            ? t.success
                            : d.schoolAverageAttendance >= 50
                                ? t.warning
                                : t.danger)),
                const SizedBox(height: 4),
                Text(d.totalAttendanceDays == 0
                    ? 'No attendance records'
                    : 'School Attendance · ${d.totalAttendanceDays} records',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: t.textMuted)),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: t.border, width: 1.2),
            ),
            child: Column(
              children: [
                Text('${d.totalTeachers}',
                    style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        color: t.primary)),
                const SizedBox(height: 4),
                Text('Total Teachers',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: t.textMuted)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _toolsRow(ThemeTokens t, BuildContext context) {
    final tools = [
      (
        'Class Results',
        Icons.insights,
        '/admin/teacher-performance/class-results'
      ),
      ('Monthly', Icons.calendar_month, '/admin/teacher-performance/monthly'),
    ];
    return Row(
      children: tools.map((tool) {
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: InkWell(
              onTap: () => context.push(tool.$3),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: t.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: t.border, width: 1.2),
                ),
                child: Row(
                  children: [
                    Icon(tool.$2, color: t.primary, size: 20),
                    const SizedBox(width: 8),
                    Text(tool.$1,
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                            color: t.textPrimary)),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _sectionHeader(ThemeTokens t, String text) => Text(text,
      style: TextStyle(
          fontSize: 14, fontWeight: FontWeight.w800, color: t.textPrimary));

  Widget _performerTile(ThemeTokens t, BuildContext context,
      TeacherPerformanceStat p, Color accent) {
    final color = p.attendancePercent >= 75
        ? t.success
        : p.attendancePercent >= 50
            ? t.warning
            : t.danger;
    return InkWell(
      onTap: () => context.push('/admin/teacher-performance/${p.id}'),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: t.border, width: 1.2),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: accent.withOpacity(0.12),
              child: Text(
                p.name.isNotEmpty ? p.name[0].toUpperCase() : '?',
                style: TextStyle(
                    color: accent, fontWeight: FontWeight.w900, fontSize: 15),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name,
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                          color: t.textPrimary)),
                  Text(
                    'Emp ${p.employeeNo}'
                    '${p.specialization != null ? ' - ${p.specialization}' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: t.textMuted),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${p.classesCount} classes | ${p.subjectsCount} subjects | ${p.timetablePeriods} periods',
                    style: TextStyle(fontSize: 10.5, color: t.textMuted),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(p.totalDays == 0 ? '—' : '${p.attendancePercent}%',
                    style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                        color: color)),
                Text(p.totalDays == 0 ? 'no records' : '${p.totalDays} days',
                    style: TextStyle(fontSize: 9.5, color: t.textMuted)),
              ],
            ),
          ],
        ),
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
}
