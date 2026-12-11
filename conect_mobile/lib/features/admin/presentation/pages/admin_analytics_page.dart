import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/theme_tokens.dart';
import '../providers/admin_analytics_provider.dart';
import 'package:go_router/go_router.dart';

class AdminAnalyticsPage extends ConsumerWidget {
  const AdminAnalyticsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);

    return Scaffold(
      backgroundColor: t.background,
      appBar: AppBar(
        title: Text(
          'Reports & Analytics',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: t.textOnPrimary,
            fontSize: 18,
          ),
        ),
        backgroundColor: t.primary,
        foregroundColor: t.textOnPrimary,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: t.textOnPrimary),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/admin/home');
            }
          },
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your School\'s Performance',
              style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: t.textPrimary),
            ),
            const SizedBox(height: 4),
            Text(
              'Fee collection, attendance, and financial health',
              style: TextStyle(fontSize: 13, color: t.textMuted),
            ),
            const SizedBox(height: 20),

            // 1. FEE COLLECTION
            _SectionCard(
              title: 'Fee Collection',
              subtitle: 'Paid fees per month',
              child: const _SchoolFeeBarChart(),
            ),
            const SizedBox(height: 20),

            // 2. ATTENDANCE TREND
            _SectionCard(
              title: 'Attendance Trend (last 30 days)',
              subtitle: 'Daily student attendance %',
              child: const _SchoolAttendanceLineChart(),
            ),
            const SizedBox(height: 20),

            // 3. FEE STATUS
            _SectionCard(
              title: 'Fee Status',
              subtitle: 'Distribution across statuses',
              child: const _SchoolFeeStatusDonut(),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// SECTION CARD
// ─────────────────────────────────────────────────────────────
class _SectionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;
  const _SectionCard(
      {required this.title, required this.subtitle, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E5E5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style:
                  const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(subtitle,
              style: const TextStyle(fontSize: 12, color: Colors.grey)),
          const SizedBox(height: 16),
          SizedBox(height: 240, child: child),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// FEE COLLECTION BAR CHART
// ─────────────────────────────────────────────────────────────
class _SchoolFeeBarChart extends ConsumerWidget {
  const _SchoolFeeBarChart();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(schoolFeeCollectionProvider);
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
                    color: t.accent)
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

// ─────────────────────────────────────────────────────────────
// ATTENDANCE LINE CHART
// ─────────────────────────────────────────────────────────────
class _SchoolAttendanceLineChart extends ConsumerWidget {
  const _SchoolAttendanceLineChart();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(schoolAttendanceTrendProvider);
    return async.when(
      loading: () => Center(child: CircularProgressIndicator(color: t.primary)),
      error: (e, _) =>
          Center(child: Text('$e', style: TextStyle(color: t.danger))),
      data: (rows) {
        if (rows.isEmpty)
          return Center(
              child: Text('No attendance data yet',
                  style: TextStyle(color: t.textMuted)));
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
                    FlLine(color: t.border, strokeWidth: 1)),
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
                          style: TextStyle(fontSize: 10, color: t.textMuted)))),
              bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 26,
                      interval: (rows.length / 5).clamp(1, 20).toDouble(),
                      getTitlesWidget: (v, _) {
                        final i = v.toInt();
                        if (i < 0 || i >= rows.length) return const SizedBox();
                        final d = rows[i]['date'] as String;
                        return Text(d.substring(5),
                            style: TextStyle(fontSize: 9, color: t.textMuted));
                      })),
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
                          t.primary.withOpacity(0.02)
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter)),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────
// FEE STATUS DONUT
// ─────────────────────────────────────────────────────────────
class _SchoolFeeStatusDonut extends ConsumerWidget {
  const _SchoolFeeStatusDonut();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(schoolFeeStatusProvider);
    return async.when(
      loading: () => Center(child: CircularProgressIndicator(color: t.primary)),
      error: (e, _) =>
          Center(child: Text('$e', style: TextStyle(color: t.danger))),
      data: (rows) {
        final total =
            rows.fold<int>(0, (s, r) => s + (r['count'] as num).toInt());
        if (total == 0)
          return Center(
              child: Text('No fee records yet',
                  style: TextStyle(color: t.textMuted)));

        final palette = <String, Color>{
          'PAID': t.success,
          'PENDING': t.warning,
          'OVERDUE': t.danger,
          'PARTIAL': t.secondary
        };

        return Row(
          children: [
            Expanded(
                child: PieChart(PieChartData(
                    sectionsSpace: 3,
                    centerSpaceRadius: 46,
                    sections: rows.map((r) {
                      final s = r['status'] as String;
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
                    }).toList()))),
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
