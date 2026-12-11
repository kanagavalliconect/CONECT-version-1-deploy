import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../../features/admin/presentation/pages/super_admin/super_admin_reports_provider.dart';

class ReportsAnalyticsPage extends ConsumerWidget {
  const ReportsAnalyticsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Reports & Analytics',
              style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: t.textPrimary)),
          const SizedBox(height: 4),
          Text('Live platform-wide metrics',
              style: TextStyle(fontSize: 13, color: t.textMuted)),
          const SizedBox(height: 20),

          // â”€â”€ KPI cards â”€â”€
          const _KpiGrid(),
          const SizedBox(height: 20),

          // â”€â”€ Institution growth (bar) â”€â”€
          const _SectionCard(
            title: 'Institution Registration Trend',
            subtitle: 'New schools onboarded per month',
            child: _RegistrationBarChart(),
          ),
          const SizedBox(height: 20),
          // â”€â”€ SaaS Revenue Trend (Replaces Fee Collection) â”€â”€
          const _SectionCard(
            title: 'SaaS Revenue Trend',
            subtitle: 'Total revenue generated from school subscriptions',
            child: _RevenueBarChart(),
          ),
          const SizedBox(height: 20),

          // â”€â”€ Platform Role Distribution (Replaces Fee Status) â”€â”€
          const _SectionCard(
            title: 'Platform Role Distribution',
            subtitle: 'Total users across all schools',
            child: _RoleDistributionDonut(),
          ),
          const SizedBox(height: 20),

          // â”€â”€ Users by role â”€â”€
          const _SectionCard(
            title: 'Users by Role',
            subtitle: 'Platform-wide role distribution',
            child: _UsersByRoleChart(),
          ),
          const SizedBox(height: 20),

          // â”€â”€ School breakdown table â”€â”€
          const _SchoolBreakdownTable(),
        ],
      ),
    );
  }
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// KPI grid
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class _KpiGrid extends ConsumerWidget {
  const _KpiGrid();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(overviewProvider);

    return async.when(
      loading: () => GridView.count(
        crossAxisCount: 4,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 2.1,
        children: List.generate(
          7,
          (_) => Container(
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: t.border),
            ),
            child: Center(
                child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: t.primary))),
          ),
        ),
      ),
      error: (e, _) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: t.danger)),
        child: Text('Failed: $e', style: TextStyle(color: t.danger)),
      ),
      data: (d) {
        final items = <_Kpi>[
          _Kpi('Institutions', d['totalInstitutions'], Icons.school_outlined),
          _Kpi('Active', d['activeInstitutions'], Icons.verified_outlined,
              color: t.success),
          _Kpi('Admins', d['totalAdmins'], Icons.admin_panel_settings_outlined),
          _Kpi('Teachers', d['totalTeachers'], Icons.co_present_outlined),
          _Kpi('Students', d['totalStudents'], Icons.groups_outlined),
          _Kpi('Parents', d['totalParents'], Icons.family_restroom_outlined),
          _Kpi('All Users', d['totalUsers'], Icons.people_outline),
        ];
        return LayoutBuilder(builder: (_, c) {
          final cols = c.maxWidth > 1200
              ? 4
              : c.maxWidth > 700
                  ? 3
                  : 2;
          return GridView.count(
            crossAxisCount: cols,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 2.1,
            children: items.map((k) => _KpiCard(k: k)).toList(),
          );
        });
      },
    );
  }
}

class _Kpi {
  final String label;
  final dynamic value;
  final IconData icon;
  final Color? color;
  const _Kpi(this.label, this.value, this.icon, {this.color});
}

class _KpiCard extends ConsumerWidget {
  final _Kpi k;
  const _KpiCard({required this.k});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final accent = k.color ?? t.primary;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: accent.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(k.icon, size: 18, color: accent),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('${k.value ?? 0}',
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: t.textPrimary)),
                Text(k.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: t.textMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// Shared section card
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class _SectionCard extends ConsumerWidget {
  final String title;
  final String subtitle;
  final Widget child;
  const _SectionCard(
      {required this.title, required this.subtitle, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: t.textPrimary)),
          const SizedBox(height: 2),
          Text(subtitle, style: TextStyle(fontSize: 12, color: t.textMuted)),
          const SizedBox(height: 14),
          SizedBox(height: 240, child: child),
        ],
      ),
    );
  }
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// Bar chart â€” Institution registration trend
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class _RegistrationBarChart extends ConsumerWidget {
  const _RegistrationBarChart();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(registrationTrendProvider);
    return async.when(
      loading: () => Center(child: CircularProgressIndicator(color: t.primary)),
      error: (e, _) =>
          Center(child: Text('$e', style: TextStyle(color: t.danger))),
      data: (rows) {
        if (rows.isEmpty) {
          return Center(
              child: Text('No data yet', style: TextStyle(color: t.textMuted)));
        }
        final maxY = rows
                .map((r) => (r['count'] as num).toDouble())
                .reduce((a, b) => a > b ? a : b) *
            1.2;
        return BarChart(
          BarChartData(
            alignment: BarChartAlignment.spaceAround,
            maxY: maxY == 0 ? 1 : maxY,
            borderData: FlBorderData(show: false),
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: (maxY == 0 ? 1 : maxY) / 4,
              getDrawingHorizontalLine: (_) =>
                  FlLine(color: t.border, strokeWidth: 1),
            ),
            titlesData: FlTitlesData(
              topTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 30,
                  interval: (maxY == 0 ? 1 : maxY) / 4,
                  getTitlesWidget: (v, _) => Text(
                    v.toInt().toString(),
                    style: TextStyle(fontSize: 10, color: t.textMuted),
                  ),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 26,
                  getTitlesWidget: (v, _) {
                    final i = v.toInt();
                    if (i < 0 || i >= rows.length) return const SizedBox();
                    final m = rows[i]['month'] as String; // YYYY-MM
                    return Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(m.substring(5),
                          style: TextStyle(fontSize: 10, color: t.textMuted)),
                    );
                  },
                ),
              ),
            ),
            barGroups: List.generate(rows.length, (i) {
              final v = (rows[i]['count'] as num).toDouble();
              return BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: v,
                    width: 16,
                    borderRadius: BorderRadius.circular(6),
                    gradient: LinearGradient(
                      colors: [t.primary, t.primary.withOpacity(0.65)],
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                    ),
                  ),
                ],
              );
            }),
          ),
        );
      },
    );
  }
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// Line chart â€” Attendance trend
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class _AttendanceLineChart extends ConsumerWidget {
  const _AttendanceLineChart();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(attendanceTrendProvider);
    return async.when(
      loading: () => Center(child: CircularProgressIndicator(color: t.primary)),
      error: (e, _) =>
          Center(child: Text('$e', style: TextStyle(color: t.danger))),
      data: (rows) {
        if (rows.isEmpty) {
          return Center(
              child: Text('No attendance data yet',
                  style: TextStyle(color: t.textMuted)));
        }
        final spots = <FlSpot>[];
        for (var i = 0; i < rows.length; i++) {
          spots.add(
              FlSpot(i.toDouble(), (rows[i]['percent'] as num).toDouble()));
        }
        return LineChart(
          LineChartData(
            minY: 0,
            maxY: 100,
            borderData: FlBorderData(show: false),
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: 25,
              getDrawingHorizontalLine: (_) =>
                  FlLine(color: t.border, strokeWidth: 1),
            ),
            titlesData: FlTitlesData(
              topTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  interval: 25,
                  reservedSize: 34,
                  getTitlesWidget: (v, _) => Text('${v.toInt()}%',
                      style: TextStyle(fontSize: 10, color: t.textMuted)),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 26,
                  interval: (rows.length / 5).clamp(1, 20).toDouble(),
                  getTitlesWidget: (v, _) {
                    final i = v.toInt();
                    if (i < 0 || i >= rows.length) return const SizedBox();
                    final d = rows[i]['date'] as String; // YYYY-MM-DD
                    return Text(d.substring(5),
                        style: TextStyle(fontSize: 9, color: t.textMuted));
                  },
                ),
              ),
            ),
            lineTouchData: LineTouchData(
              touchTooltipData: LineTouchTooltipData(
                getTooltipColor: (_) => t.primary,
                getTooltipItems: (touched) => touched
                    .map((s) => LineTooltipItem(
                          '${s.y.toStringAsFixed(0)}%',
                          const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 11),
                        ))
                    .toList(),
              ),
            ),
            lineBarsData: [
              LineChartBarData(
                spots: spots,
                isCurved: true,
                color: t.primary,
                barWidth: 2.5,
                dotData: const FlDotData(show: false),
                belowBarData: BarAreaData(
                  show: true,
                  gradient: LinearGradient(
                    colors: [
                      t.primary.withOpacity(0.25),
                      t.primary.withOpacity(0.02),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// Bar â€” Fee collection per month
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class _FeeBarChart extends ConsumerWidget {
  const _FeeBarChart();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(feeCollectionProvider);
    return async.when(
      loading: () => Center(child: CircularProgressIndicator(color: t.primary)),
      error: (e, _) =>
          Center(child: Text('$e', style: TextStyle(color: t.danger))),
      data: (rows) {
        if (rows.isEmpty || rows.every((r) => (r['total'] as num) == 0)) {
          return Center(
              child: Text('No fee data yet',
                  style: TextStyle(color: t.textMuted)));
        }
        final maxY = rows
                .map((r) => (r['total'] as num).toDouble())
                .reduce((a, b) => a > b ? a : b) *
            1.2;
        return BarChart(
          BarChartData(
            alignment: BarChartAlignment.spaceAround,
            maxY: maxY == 0 ? 1 : maxY,
            borderData: FlBorderData(show: false),
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: (maxY == 0 ? 1 : maxY) / 4,
              getDrawingHorizontalLine: (_) =>
                  FlLine(color: t.border, strokeWidth: 1),
            ),
            titlesData: FlTitlesData(
              topTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 40,
                  interval: (maxY == 0 ? 1 : maxY) / 4,
                  getTitlesWidget: (v, _) => Text(
                    _compact(v),
                    style: TextStyle(fontSize: 10, color: t.textMuted),
                  ),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 26,
                  getTitlesWidget: (v, _) {
                    final i = v.toInt();
                    if (i < 0 || i >= rows.length) return const SizedBox();
                    return Text((rows[i]['month'] as String).substring(5),
                        style: TextStyle(fontSize: 10, color: t.textMuted));
                  },
                ),
              ),
            ),
            barGroups: List.generate(rows.length, (i) {
              final v = (rows[i]['total'] as num).toDouble();
              return BarChartGroupData(x: i, barRods: [
                BarChartRodData(
                  toY: v,
                  width: 16,
                  borderRadius: BorderRadius.circular(6),
                  gradient: LinearGradient(
                    colors: [t.accent, t.accent.withOpacity(0.6)],
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                  ),
                ),
              ]);
            }),
          ),
        );
      },
    );
  }

  static String _compact(num v) {
    if (v >= 100000) return '${(v / 100000).toStringAsFixed(1)}L';
    if (v >= 1000) return '${(v / 1000).toStringAsFixed(0)}K';
    return v.toInt().toString();
  }
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// SAAS REVENUE BAR CHART (Replaces Fee Collection)
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class _RevenueBarChart extends ConsumerWidget {
  const _RevenueBarChart();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(feeCollectionProvider);
    return async.when(
      loading: () => Center(child: CircularProgressIndicator(color: t.primary)),
      error: (e, _) =>
          Center(child: Text('$e', style: TextStyle(color: t.danger))),
      data: (rows) {
        if (rows.isEmpty || rows.every((r) => (r['total'] as num) == 0)) {
          return Center(
              child: Text('No revenue data yet',
                  style: TextStyle(color: t.textMuted)));
        }
        final maxY = rows
                .map((r) => (r['total'] as num).toDouble())
                .reduce((a, b) => a > b ? a : b) *
            1.2;
        return BarChart(
          BarChartData(
            alignment: BarChartAlignment.spaceAround,
            maxY: maxY == 0 ? 1 : maxY,
            borderData: FlBorderData(show: false),
            gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                horizontalInterval: (maxY == 0 ? 1 : maxY) / 4,
                getDrawingHorizontalLine: (_) =>
                    FlLine(color: t.border, strokeWidth: 1)),
            titlesData: FlTitlesData(
              topTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 40,
                      interval: (maxY == 0 ? 1 : maxY) / 4,
                      getTitlesWidget: (v, _) => Text(_compact(v),
                          style: TextStyle(fontSize: 10, color: t.textMuted)))),
              bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 26,
                      getTitlesWidget: (v, _) {
                        final i = v.toInt();
                        if (i < 0 || i >= rows.length) return const SizedBox();
                        return Text((rows[i]['month'] as String).substring(5),
                            style: TextStyle(fontSize: 10, color: t.textMuted));
                      })),
            ),
            barGroups: List.generate(rows.length, (i) {
              final v = (rows[i]['total'] as num).toDouble();
              return BarChartGroupData(x: i, barRods: [
                BarChartRodData(
                    toY: v,
                    width: 16,
                    borderRadius: BorderRadius.circular(6),
                    color: t.success)
              ]);
            }),
          ),
        );
      },
    );
  }

  static String _compact(num v) => v >= 100000
      ? '${(v / 100000).toStringAsFixed(1)}L'
      : v >= 1000
          ? '${(v / 1000).toStringAsFixed(0)}K'
          : v.toInt().toString();
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// PLATFORM ROLE DONUT (Replaces Fee Status)
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class _RoleDistributionDonut extends ConsumerWidget {
  const _RoleDistributionDonut();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(usersByRoleProvider);
    return async.when(
      loading: () => Center(child: CircularProgressIndicator(color: t.primary)),
      error: (e, _) =>
          Center(child: Text('$e', style: TextStyle(color: t.danger))),
      data: (rows) {
        final total =
            rows.fold<int>(0, (s, r) => s + (r['count'] as num).toInt());
        if (total == 0)
          return Center(
              child:
                  Text('No users yet', style: TextStyle(color: t.textMuted)));

        final palette = <String, Color>{
          'STUDENT': t.primary,
          'TEACHER': t.accent,
          'ADMIN': t.danger,
          'PARENT': t.purple,
          'SUPER_ADMIN': t.success
        };

        return Row(
          children: [
            Expanded(
              child: PieChart(PieChartData(
                  sectionsSpace: 3,
                  centerSpaceRadius: 46,
                  sections: rows.map((r) {
                    final s = r['role'] as String;
                    final c = (r['count'] as num).toDouble();
                    return PieChartSectionData(
                        color: palette[s] ?? t.textMuted,
                        value: c,
                        title: '${(c / total * 100).toStringAsFixed(0)}%',
                        radius: 48,
                        titleStyle: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Colors.white));
                  }).toList())),
            ),
            const SizedBox(width: 12),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: rows.map((r) {
                final s = r['role'] as String;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(children: [
                    Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                            color: palette[s] ?? t.textMuted,
                            borderRadius: BorderRadius.circular(3))),
                    const SizedBox(width: 8),
                    Text('$s (${r['count']})',
                        style: TextStyle(fontSize: 11, color: t.textPrimary)),
                  ]),
                );
              }).toList(),
            ),
          ],
        );
      },
    );
  }
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// Donut â€” Fee status
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class _FeeStatusDonut extends ConsumerWidget {
  const _FeeStatusDonut();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(feeStatusProvider);
    return async.when(
      loading: () => Center(child: CircularProgressIndicator(color: t.primary)),
      error: (e, _) =>
          Center(child: Text('$e', style: TextStyle(color: t.danger))),
      data: (rows) {
        final total =
            rows.fold<int>(0, (s, r) => s + (r['count'] as num).toInt());
        if (total == 0) {
          return Center(
              child: Text('No fee records yet',
                  style: TextStyle(color: t.textMuted)));
        }
        final palette = <String, Color>{
          'PAID': t.success,
          'PENDING': t.warning,
          'OVERDUE': t.danger,
          'PARTIAL': t.secondary,
        };
        return Row(
          children: [
            Expanded(
              child: PieChart(
                PieChartData(
                  sectionsSpace: 3,
                  centerSpaceRadius: 46,
                  sections: rows.map((r) {
                    final s = r['status'] as String;
                    final c = (r['count'] as num).toDouble();
                    final pct = (c / total * 100);
                    return PieChartSectionData(
                      color: palette[s] ?? t.textMuted,
                      value: c,
                      title: '${pct.toStringAsFixed(0)}%',
                      radius: 48,
                      titleStyle: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white),
                    );
                  }).toList(),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: rows.map((r) {
                final s = r['status'] as String;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                          color: palette[s] ?? t.textMuted,
                          borderRadius: BorderRadius.circular(3)),
                    ),
                    const SizedBox(width: 8),
                    Text('$s (${r['count']})',
                        style: TextStyle(fontSize: 11, color: t.textPrimary)),
                  ]),
                );
              }).toList(),
            ),
          ],
        );
      },
    );
  }
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// Horizontal bar â€” Users by role
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class _UsersByRoleChart extends ConsumerWidget {
  const _UsersByRoleChart();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(usersByRoleProvider);
    return async.when(
      loading: () => Center(child: CircularProgressIndicator(color: t.primary)),
      error: (e, _) =>
          Center(child: Text('$e', style: TextStyle(color: t.danger))),
      data: (rows) {
        if (rows.isEmpty) {
          return Center(
              child: Text('No users', style: TextStyle(color: t.textMuted)));
        }
        final max = rows
            .map((r) => (r['count'] as num).toDouble())
            .reduce((a, b) => a > b ? a : b);
        return ListView.separated(
          itemCount: rows.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (_, i) {
            final r = rows[i];
            final c = (r['count'] as num).toDouble();
            final frac = max == 0 ? 0.0 : c / max;
            return Row(children: [
              SizedBox(
                width: 110,
                child: Text(r['role'].toString().replaceAll('_', ' '),
                    style: TextStyle(fontSize: 12, color: t.textPrimary)),
              ),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: frac,
                    minHeight: 14,
                    backgroundColor: t.surfaceAlt,
                    valueColor: AlwaysStoppedAnimation(t.primary),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 40,
                child: Text('${r['count']}',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: t.textPrimary)),
              ),
            ]);
          },
        );
      },
    );
  }
}

// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
// School breakdown table
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class _SchoolBreakdownTable extends ConsumerWidget {
  const _SchoolBreakdownTable();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(schoolsBreakdownProvider);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('School-wise Breakdown',
              style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: t.textPrimary)),
          const SizedBox(height: 12),
          async.when(
            loading: () => const Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: CircularProgressIndicator())),
            error: (e, _) => Text('$e', style: TextStyle(color: t.danger)),
            data: (rows) {
              if (rows.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text('No institutions registered yet',
                      style: TextStyle(color: t.textMuted)),
                );
              }
              return Table(
                columnWidths: const {
                  0: FlexColumnWidth(2.4),
                  1: FlexColumnWidth(1.1),
                  2: FlexColumnWidth(0.9),
                  3: FlexColumnWidth(0.9),
                  4: FlexColumnWidth(1),
                },
                border: TableBorder(
                  horizontalInside: BorderSide(color: t.border, width: 0.6),
                ),
                children: [
                  TableRow(
                    children: ['School', 'Status', 'Students', 'Teachers', '']
                        .map((h) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Text(h,
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: t.textMuted)),
                            ))
                        .toList(),
                  ),
                  ...rows.map((r) {
                    final status = (r['status'] ?? '').toString();
                    final active = status == 'ACTIVE';
                    return TableRow(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(r['name'] ?? '-',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: t.textPrimary)),
                              Text('${r['code']} Â· ${r['type']}',
                                  style: TextStyle(
                                      fontSize: 11, color: t.textMuted)),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: (active ? t.success : t.warning)
                                  .withOpacity(0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(status,
                                style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: active ? t.success : t.warning)),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text('${r['students']}',
                              style: TextStyle(
                                  fontSize: 13,
                                  color: t.textPrimary,
                                  fontWeight: FontWeight.w600)),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text('${r['teachers']}',
                              style: TextStyle(
                                  fontSize: 13,
                                  color: t.textPrimary,
                                  fontWeight: FontWeight.w600)),
                        ),
                        IconButton(
                          icon: Icon(Icons.arrow_forward_ios_rounded,
                              size: 14, color: t.primary),
                          onPressed: () =>
                              context.push('/admin/institutions/${r['id']}'),
                        ),
                      ],
                    );
                  }),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
