import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/theme_tokens.dart';
import '../widgets/charts/attendance_donut.dart';
import '../widgets/charts/class_strength_bar.dart';
import '../widgets/charts/class_attendance_stacked.dart';
import '../widgets/charts/fee_status_donut.dart';
import '../widgets/charts/fee_progress_ring.dart';
import '../widgets/charts/attendance_trend_line.dart';
import '../widgets/charts/fee_monthly_line.dart';
import '../widgets/charts/teacher_attendance_bar.dart';
import '../widgets/charts/academic_results_bar.dart';
import '../widgets/charts/admissions_funnel.dart';

class ChartsFullscreenPage extends ConsumerStatefulWidget {
  final String initial;

  const ChartsFullscreenPage({
    super.key,
    this.initial = 'attendance',
  });

  @override
  ConsumerState<ChartsFullscreenPage> createState() => _State();
}

class _State extends ConsumerState<ChartsFullscreenPage> {
  late String _active;

  @override
  void initState() {
    super.initState();
    _active = widget.initial;
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);

    final tabs = <String, (String, Widget)>{
      'attendance': ('Attendance Distribution', const AttendanceDonutChart()),
      'class-strength': ('Class Strength', const ClassStrengthBarChart()),
      'class-attendance': (
        'Class-wise Attendance',
        const ClassAttendanceStackedChart()
      ),
      'fee-status': ('Fee Status', const FeeStatusDonutChart()),
      'fee-progress': ('Fee Progress', const FeeProgressRing()),
      'attendance-trend': ('Attendance Trend', const AttendanceTrendLine()),
      'fee-monthly': ('Monthly Fee Collection', const FeeMonthlyLine()),
      'teacher-attendance': (
        'Teacher Attendance',
        const TeacherAttendanceBar()
      ),
      'academic-results': ('Academic Results', const AcademicResultsBar()),
      'admissions-funnel': ('Admissions Funnel', AdmissionsFunnel()),
    };

    return Scaffold(
      backgroundColor: t.background,
      appBar: AppBar(
        backgroundColor: t.primary,
        foregroundColor: Colors.white,
        title: Text(tabs[_active]?.$1 ?? 'Charts'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Close fullscreen charts',
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/admin/dashboard');
            }
          },
        ),
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(12),
            child: Row(
              children: tabs.entries.map((e) {
                final active = e.key == _active;

                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: GestureDetector(
                    onTap: () => setState(() => _active = e.key),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: active ? t.primary : t.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: active ? t.primary : t.border,
                        ),
                      ),
                      child: Text(
                        e.value.$1,
                        style: TextStyle(
                          fontSize: 11,
                          color: active ? Colors.white : t.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: tabs[_active]?.$2 ?? const SizedBox.shrink(),
            ),
          ),
        ],
      ),
    );
  }
}
