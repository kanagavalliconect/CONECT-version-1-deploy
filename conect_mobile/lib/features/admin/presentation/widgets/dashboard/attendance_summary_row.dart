import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../../core/theme/theme_tokens.dart';
import '../../../../../shared/widgets/admin/admin_ui.dart';
import '../../data/models/dashboard_v3_models.dart';

class AttendanceSummaryRow extends ConsumerWidget {
  final AttendanceSummary attendance;
  const AttendanceSummaryRow({super.key, required this.attendance});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final s = attendance.students;
    final tr = attendance.teachers;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminStatGrid(
          desktopColumns: 4,
          tabletColumns: 2,
          mobileColumns: 2,
          children: [
            AdminStatCard(
              title: 'Students Present',
              value: '${s.present}',
              icon: Icons.check_circle_outline,
              tone: AdminTone.success,
              supportingText: s.isHoliday
                  ? 'Holiday'
                  : '${s.presentPercentOfMarked}% of marked',
              trend: s.trend != 0
                  ? AdminTrend(
                      '${s.trend > 0 ? '+' : ''}${s.trend}%',
                      direction: s.trend > 0
                          ? AdminTrendDirection.up
                          : AdminTrendDirection.down,
                    )
                  : null,
              onTap: () =>
                  context.push('/admin/attendance/daily?filter=PRESENT'),
            ),
            AdminStatCard(
              title: 'Students Absent',
              value: '${s.absent}',
              icon: Icons.cancel_outlined,
              tone: AdminTone.danger,
              supportingText: s.isHoliday
                  ? 'Holiday'
                  : 'Late ${s.late} · Leave ${s.onLeave}',
              onTap: () =>
                  context.push('/admin/attendance/daily?filter=ABSENT'),
            ),
            AdminStatCard(
              title: 'Teachers Present',
              value: '${tr.present}',
              icon: Icons.co_present_outlined,
              tone: AdminTone.success,
              supportingText: '${tr.presentPercent}%',
              onTap: () => context.push('/admin/teachers'),
            ),
            AdminStatCard(
              title: 'Unmarked',
              value: '${s.unmarked}',
              icon: Icons.help_outline,
              tone: AdminTone.warning,
              supportingText: 'Teachers: ${tr.unmarked}',
              onTap: () => context.push('/admin/attendance'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _CompletionBar(
          percent: s.markedPercent,
          label: 'Attendance marking completion',
          t: t,
        ),
      ],
    );
  }
}

class _CompletionBar extends StatelessWidget {
  final int percent;
  final String label;
  final ThemeTokens t;
  const _CompletionBar({
    required this.percent,
    required this.label,
    required this.t,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AdminSpacing.lg),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(AdminRadius.card),
        border: Border.all(
          color: Color.lerp(t.border, t.surface, 0.45) ?? t.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(label, style: AdminText.caption(t)),
              const Spacer(),
              Text('$percent%',
                  style: AdminText.bodyStrong(t).copyWith(color: t.primary)),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: (percent / 100).clamp(0, 1).toDouble(),
              minHeight: 8,
              backgroundColor: t.surfaceAlt,
              valueColor: AlwaysStoppedAnimation(t.primary),
            ),
          ),
        ],
      ),
    );
  }
}
