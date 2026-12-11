import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/theme_tokens.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../../shared/widgets/admin/admin_ui.dart';
import '../data/models/dashboard_v3_models.dart';
import '../providers/attendance_provider.dart';
import '../providers/admin_analytics_provider.dart';
import '../providers/charts_provider.dart';

// ── Phase 1 dashboard widgets ──
import '../widgets/dashboard/welcome_header.dart';
import '../widgets/dashboard/strength_card_row.dart';
import '../widgets/dashboard/attendance_summary_row.dart';
import '../widgets/dashboard/fee_summary_card.dart';
import '../widgets/dashboard/fee_class_table.dart';
import '../widgets/dashboard/teacher_analytics_strip.dart';
import '../widgets/dashboard/academic_overview_strip.dart';
import '../widgets/dashboard/action_center.dart';

// ── Dashboard operations ──
import '../widgets/dashboard/timetable_panel.dart';
import '../widgets/dashboard/data_freshness_indicator.dart';
import '../widgets/teacher_attendance_overview.dart';

// Keep the historical attendance trend; summary counts are shown above.
import '../widgets/charts/attendance_trend_line.dart';

class AdminHomePage extends ConsumerStatefulWidget {
  const AdminHomePage({super.key});
  @override
  ConsumerState<AdminHomePage> createState() => _AdminHomePageState();
}

class _AdminHomePageState extends ConsumerState<AdminHomePage> {
  String _range = 'today';

  Future<void> _signInAgain() async {
    await ref.read(authProvider.notifier).logout();
    if (mounted) context.go('/login');
  }

  Future<void> _refreshAll() async {
    ref.invalidate(dashboardV3Provider(_range));
    ref.invalidate(classWiseFeesV3Provider);
    ref.invalidate(teachersSummaryV3Provider);
    ref.invalidate(academicOverviewV3Provider);
    ref.invalidate(attendanceTrendProvider);
    ref.invalidate(operationsPanelProvider);
    ref.invalidate(teacherRecordsProvider(
      TeacherAttendanceFilter(date: DateTime.now()),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final dashAsync = ref.watch(dashboardV3Provider(_range));

    return AdminPage(
      onRefresh: _refreshAll,
      header: const AdminPageHeader(
        title: 'Dashboard',
        subtitle: 'Institution performance overview',
        includeHome: false,
      ),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _RangeChips(
              selected: _range,
              onChanged: (v) {
                setState(() => _range = v);
              },
              t: t,
            ),
            const SizedBox(height: 14),
            dashAsync.when(
              loading: () => const AdminSkeletonStatCard(),
              error: (e, _) {
                final message = e.toString();
                final sessionExpired = message.contains('HTTP 401');
                return AdminErrorState(
                  message: message,
                  onRetry: () => ref.invalidate(dashboardV3Provider(_range)),
                  onSignInAgain: sessionExpired ? _signInAgain : null,
                );
              },
              data: (d) => _Body(data: d, range: _range, t: t),
            ),
          ],
        ),
      ],
    );
  }
}

class _RangeChips extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onChanged;
  final ThemeTokens t;
  const _RangeChips({
    required this.selected,
    required this.onChanged,
    required this.t,
  });

  @override
  Widget build(BuildContext context) {
    const ranges = {
      'today': 'Today',
      'yesterday': 'Yesterday',
      'week': 'This Week',
      'month': 'This Month',
    };
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: ranges.entries.map((e) {
          final active = selected == e.key;
          final inactiveBorder =
              Color.lerp(t.border, t.surface, 0.45) ?? t.border;
          return Padding(
            padding: const EdgeInsets.only(right: 9),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(30),
                onTap: () => onChanged(e.key),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 17,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: active ? t.primary : t.surface,
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: active ? t.primary : inactiveBorder,
                    ),
                    boxShadow: active
                        ? [
                            BoxShadow(
                              color: t.primary.withValues(alpha: 0.12),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ]
                        : const [],
                  ),
                  child: Text(
                    e.value,
                    style: TextStyle(
                      color: active ? Colors.white : t.textPrimary,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  final DashboardV3 data;
  final String range;
  final ThemeTokens t;
  const _Body({required this.data, required this.range, required this.t});

  Widget _sectionTitle(String label) => LayoutBuilder(
        builder: (context, _) {
          final compact = MediaQuery.sizeOf(context).width < 600;
          return Padding(
            padding: EdgeInsets.only(
              top: compact ? 19 : 24,
              bottom: compact ? 10 : 12,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 4,
                  height: compact ? 20 : 22,
                  decoration: BoxDecoration(
                    color: t.primary,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: compact ? 14 : 15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                      color: t.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mobile = MediaQuery.sizeOf(context).width < 600;
    final feesAsync = ref.watch(classWiseFeesV3Provider);
    final teachersAsync = ref.watch(teachersSummaryV3Provider);
    final academicAsync = ref.watch(academicOverviewV3Provider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── 1. Welcome ──
        WelcomeHeader(welcome: data.welcome, meta: data.meta),

        // ── 2. Strength ──
        _sectionTitle('Institution Strength'),
        StrengthCardRow(students: data.students, teachers: data.teachers),

        // ── 3. Today's Attendance ──
        _sectionTitle(switch (range) {
          'yesterday' => 'Yesterday\'s Attendance',
          'week' => 'Attendance This Week',
          'month' => 'Attendance This Month',
          _ => 'Today\'s Attendance',
        }),
        AttendanceSummaryRow(attendance: data.attendance),

        _sectionTitle('Teacher Self-Attendance'),
        const TeacherAttendanceOverview(),

        // ── 4. Fees ──
        _sectionTitle('Fee Collection'),
        FeeSummaryCard(fees: data.fees),
        const SizedBox(height: 12),
        feesAsync.when(
          loading: () => const LinearProgressIndicator(minHeight: 2),
          error: (e, _) =>
              Text('Failed to load: $e', style: TextStyle(color: t.danger)),
          data: (rows) => FeeClassTable(rows: rows),
        ),

        // ── 5. Teachers ──
        _sectionTitle('Teacher Overview'),
        teachersAsync.when(
          loading: () => const LinearProgressIndicator(minHeight: 2),
          error: (e, _) =>
              Text('Failed to load: $e', style: TextStyle(color: t.danger)),
          data: (s) => TeacherAnalyticsStrip(summary: s),
        ),

        // ── 6. Academics ──
        _sectionTitle('Academic Performance'),
        academicAsync.when(
          loading: () => const LinearProgressIndicator(minHeight: 2),
          error: (e, _) =>
              Text('Failed to load: $e', style: TextStyle(color: t.danger)),
          data: (a) => AcademicOverviewStrip(data: a),
        ),

        // ── 7. Historical trend (not repeated in the summary cards) ──
        _sectionTitle('Attendance Trend'),
        _ChartCard(
          title: 'Attendance Trend (30 days)',
          onExpand: () => context.push('/admin/charts?chart=attendance-trend'),
          t: t,
          child: SizedBox(
            height: mobile ? 195 : 220,
            child: const AttendanceTrendLine(),
          ),
        ),
        const SizedBox(height: 12),

        // ── 8. Daily Operations ──
        _sectionTitle('Daily Operations'),
        const TimetablePanel(),
        // ── 9. Alerts ──
        if (_hasAlerts(data.alerts)) ...[
          Padding(
            padding: const EdgeInsets.only(top: 20, bottom: 10),
            child: Row(
              children: [
                Text('Needs Your Attention',
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: t.textPrimary)),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => context.push('/admin/alerts'),
                  icon: Icon(Icons.chevron_right, size: 16, color: t.primary),
                  label: Text('View all',
                      style: TextStyle(color: t.primary, fontSize: 12)),
                ),
              ],
            ),
          ),
          ActionCenter(alerts: data.alerts),
        ],

        // ── 10. Upcoming Exams ──
        if (data.upcomingExams.isNotEmpty) ...[
          _sectionTitle('Upcoming Exams'),
          ...data.upcomingExams.map((e) => Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
                decoration: BoxDecoration(
                  color: t.surface,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.025),
                      blurRadius: 12,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: t.primary.withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      Icons.event_note_outlined,
                      color: t.primary,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(e.name,
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                color: t.textPrimary)),
                        Text('Class ${e.classLabel}',
                            style: TextStyle(fontSize: 11, color: t.textMuted)),
                      ],
                    ),
                  ),
                  Text(
                    e.startDate.toIso8601String().split('T').first,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: t.textMuted,
                    ),
                  ),
                ]),
              )),
        ],

        // ── 11. Data freshness ──
        const SizedBox(height: 16),
        DataFreshnessIndicator(
          generatedAt: data.meta.generatedAt,
          onRefresh: () => ref.invalidate(dashboardV3Provider(range)),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  bool _hasAlerts(AlertCounts a) => a.pendingReports > 0;
}

// ─────────────────────────────────────────────────────────────
// _ChartCard — wrapped chart with expand button
// ─────────────────────────────────────────────────────────────
class _ChartCard extends StatelessWidget {
  final String title;
  final Widget child;
  final VoidCallback onExpand;
  final ThemeTokens t;
  const _ChartCard({
    required this.title,
    required this.child,
    required this.onExpand,
    required this.t,
  });

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 600;
    final borderColor = Color.lerp(t.border, t.surface, 0.42) ?? t.border;
    return Container(
      padding: EdgeInsets.fromLTRB(
        compact ? 13 : 16,
        compact ? 12 : 15,
        compact ? 13 : 16,
        compact ? 13 : 17,
      ),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(compact ? 16 : 18),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: t.textPrimary.withValues(alpha: 0.025),
            blurRadius: 14,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.15,
                    color: t.textPrimary,
                  ),
                ),
              ),
              IconButton(
                onPressed: onExpand,
                icon: Icon(Icons.open_in_full, size: 18, color: t.primary),
                tooltip: 'View chart details',
                style: IconButton.styleFrom(
                  backgroundColor: t.primary.withValues(alpha: 0.06),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}
