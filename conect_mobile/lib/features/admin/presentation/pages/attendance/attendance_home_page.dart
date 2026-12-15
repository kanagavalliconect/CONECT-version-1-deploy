import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/attendance_provider.dart';
import '../../widgets/teacher_attendance_overview.dart';

class AttendanceHomePage extends ConsumerWidget {
  const AttendanceHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(attendanceDashboardProvider);

    return Scaffold(
      backgroundColor: t.background,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: t.primary,
        foregroundColor: t.textOnPrimary,
        onPressed: () => context.push('/admin/attendance/daily'),
        icon: const Icon(Icons.fact_check_outlined),
        label: const Text('Mark Attendance',
            style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: RefreshIndicator(
        color: t.primary,
        onRefresh: () async {
          ref.invalidate(attendanceDashboardProvider);
          ref.invalidate(teacherRecordsProvider(
            TeacherAttendanceFilter(date: DateTime.now()),
          ));
        },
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
                  Text('Failed to load attendance',
                      style: TextStyle(
                          fontWeight: FontWeight.w800, color: t.textPrimary)),
                  const SizedBox(height: 6),
                  Text('$e',
                      style: TextStyle(fontSize: 12, color: t.textMuted)),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () =>
                        ref.invalidate(attendanceDashboardProvider),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
          data: (d) => Scrollbar(
            thumbVisibility: true,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                _statGrid(t, d),
                const SizedBox(height: 20),
                Text('Teacher attendance today',
                    style: TextStyle(
                        color: t.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                const TeacherAttendanceOverview(),
                const SizedBox(height: 20),
                _sectionRow(
                  t,
                  'Class-wise Attendance Today',
                  onViewMonthly: () =>
                      context.push('/admin/attendance/monthly'),
                ),
                const SizedBox(height: 10),
                if (d.classStats.isEmpty)
                  _emptyCard(t, 'No classes yet')
                else
                  ...d.classStats.map((c) => _classTile(t, c, context)),
                const SizedBox(height: 20),
                _sectionRow(t, 'Reports & Tools',
                    onViewMonthly: () =>
                        context.push('/admin/attendance/corrections')),
                const SizedBox(height: 10),
                _toolsGrid(t, context),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => context.push('/admin/attendance/teachers'),
                    icon: const Icon(Icons.co_present_outlined),
                    label: const Text('Teacher Self-Attendance'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: t.primary,
                      side: BorderSide(color: t.primary),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _statGrid(ThemeTokens t, d) {
    final stats = [
      ('Present', '${d.presentStudents}', Icons.check_circle, t.success),
      ('Absent', '${d.absentStudents}', Icons.cancel, t.danger),
      ('Late', '${d.lateStudents}', Icons.schedule, t.warning),
      (
        'Teachers',
        '${d.presentTeachers}/${d.totalTeachers}',
        Icons.person,
        t.accent
      ),
    ];
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth > 700 ? 4 : 2;
      return GridView.count(
        crossAxisCount: cols,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.5,
        children: stats.map((s) {
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: t.border, width: 1.2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(s.$3, color: s.$4, size: 22),
                const Spacer(),
                Text(s.$2,
                    style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 22,
                        color: s.$4)),
                Text(s.$1,
                    style: TextStyle(
                        fontSize: 11.5,
                        color: t.textMuted,
                        fontWeight: FontWeight.w600)),
              ],
            ),
          );
        }).toList(),
      );
    });
  }

  Widget _sectionRow(ThemeTokens t, String text,
      {required VoidCallback onViewMonthly}) {
    return Row(
      children: [
        Expanded(
          child: Text(text,
              style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: t.textPrimary)),
        ),
        TextButton.icon(
          onPressed: onViewMonthly,
          icon: Icon(Icons.chevron_right, size: 16, color: t.primary),
          label: Text('View', style: TextStyle(color: t.primary, fontSize: 12)),
        ),
      ],
    );
  }

  Widget _classTile(ThemeTokens t, c, BuildContext context) {
    final color = c.percent >= 75
        ? t.success
        : c.percent >= 50
            ? t.warning
            : t.danger;
    return Container(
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
            radius: 20,
            backgroundColor: color.withOpacity(0.12),
            child: Text(
              '${c.percent}%',
              style: TextStyle(
                  color: color, fontWeight: FontWeight.w900, fontSize: 11),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.label,
                    style: TextStyle(
                        fontWeight: FontWeight.w800, color: t.textPrimary)),
                Text(
                  '${c.present} present · ${c.absent} absent · ${c.total} total',
                  style: TextStyle(fontSize: 11, color: t.textMuted),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => context.push(
              '/admin/attendance/daily?classRoomId=${Uri.encodeComponent(c.id)}',
            ),
            child: Text('Mark',
                style: TextStyle(
                    color: t.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  Widget _toolsGrid(ThemeTokens t, BuildContext context) {
    final tools = [
      ('Daily Marking', Icons.fact_check, '/admin/attendance/daily'),
      ('Monthly Report', Icons.calendar_month, '/admin/attendance/monthly'),
      ('Corrections', Icons.history, '/admin/attendance/corrections'),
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
                child: Column(
                  children: [
                    Icon(tool.$2, color: t.primary, size: 26),
                    const SizedBox(height: 6),
                    Text(tool.$1,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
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
