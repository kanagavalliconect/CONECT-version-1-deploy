import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'super_admin_reports_provider.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/theme/theme_tokens.dart';

class ReportsAnalyticsPage extends ConsumerWidget {
  const ReportsAnalyticsPage({super.key});

  Future<void> _refreshAll(WidgetRef ref) async {
    ref.invalidate(overviewProvider);
    ref.invalidate(registrationTrendProvider);
    ref.invalidate(attendanceTrendProvider);
    ref.invalidate(feeCollectionProvider);
    ref.invalidate(feeStatusProvider);
    ref.invalidate(usersByRoleProvider);
    ref.invalidate(schoolsBreakdownProvider);
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    return RefreshIndicator(
      color: t.primary,
      onRefresh: () => _refreshAll(ref),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final horizontal = constraints.maxWidth < 600 ? 16.0 : 24.0;
          return SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(horizontal, 20, horizontal, 36),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1280),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _ReportsHero(
                      compact: constraints.maxWidth < 430,
                      onRefresh: () => _refreshAll(ref),
                    ),
                    const SizedBox(height: 24),
                    _ReportsSectionLabel(
                      title: 'Platform overview',
                      subtitle:
                          'Key indicators across your institution network',
                    ),
                    const SizedBox(height: 12),
                    const _KpiGrid(),
                    const SizedBox(height: 26),
                    const _SectionCard(
                      title: 'Institution Registration Trend',
                      subtitle: 'New institutions onboarded per month',
                      icon: Icons.apartment_outlined,
                      child: _RegistrationBarChart(),
                    ),
                    const SizedBox(height: 16),
                    const _SectionCard(
                      title: 'Users by Role',
                      subtitle: 'Platform-wide role distribution',
                      icon: Icons.groups_2_outlined,
                      child: _UsersByRoleChart(),
                    ),
                    const SizedBox(height: 16),
                    const _SchoolBreakdownTable(),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ReportsSectionLabel extends ConsumerWidget {
  final String title;
  final String subtitle;
  const _ReportsSectionLabel({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        width: 4,
        height: 42,
        decoration: BoxDecoration(
            color: t.primary, borderRadius: BorderRadius.circular(4)),
      ),
      const SizedBox(width: 11),
      Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title,
            style: TextStyle(
                color: t.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w800,
                letterSpacing: -.2)),
        const SizedBox(height: 4),
        Text(subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: t.textMuted, fontSize: 12)),
      ])),
    ]);
  }
}

class _ReportsHero extends ConsumerWidget {
  final bool compact;
  final VoidCallback onRefresh;
  const _ReportsHero({required this.compact, required this.onRefresh});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(compact ? 18 : 24, 20, 16, 20),
      decoration: BoxDecoration(
        color: t.primary,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
              color: t.primary.withOpacity(.14),
              blurRadius: 18,
              offset: const Offset(0, 7)),
        ],
      ),
      child: Row(children: [
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Reports & Analytics',
              style: TextStyle(
                  color: Colors.white.withOpacity(.72),
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.25)),
          const SizedBox(height: 7),
          Text('Live platform-wide metrics',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: Colors.white,
                  fontSize: compact ? 21 : 25,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.5)),
        ])),
        const SizedBox(width: 10),
        Column(mainAxisSize: MainAxisSize.min, children: [
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(13),
            child: IconButton(
              tooltip: 'Refresh reports',
              onPressed: onRefresh,
              icon: Icon(Icons.refresh_outlined, color: t.primary),
            ),
          ),
        ]),
      ]),
    );
  }
}

class _KpiGrid extends ConsumerWidget {
  const _KpiGrid();

  int _columns(double width) => width >= 900
      ? 4
      : width >= 680
          ? 3
          : width >= 340
              ? 2
              : 1;

  double _cardExtent(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.8);
    return 92 + (scale - 1.0) * 40;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(overviewProvider);
    return async.when(
      loading: () => LayoutBuilder(builder: (context, constraints) {
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: _columns(constraints.maxWidth),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            mainAxisExtent: _cardExtent(context),
          ),
          itemCount: 7,
          itemBuilder: (_, __) => Container(
            decoration: BoxDecoration(
              color: t.surface.withOpacity(.65),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: t.primary,
                ),
              ),
            ),
          ),
        );
      }),
      error: (e, _) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text('Failed: $e', style: TextStyle(color: t.danger)),
      ),
      data: (d) {
        final items = <_Kpi>[
          _Kpi('Institutions', d['totalInstitutions'], Icons.school_outlined,
              color: t.primary),
          _Kpi('Active', d['activeInstitutions'], Icons.verified_outlined,
              color: t.primary),
          _Kpi('Admins', d['totalAdmins'], Icons.admin_panel_settings_outlined,
              color: t.primary),
          _Kpi('Teachers', d['totalTeachers'], Icons.co_present_outlined,
              color: t.primary),
          _Kpi('Students', d['totalStudents'], Icons.groups_outlined,
              color: t.primary),
          _Kpi('Parents', d['totalParents'], Icons.family_restroom_outlined,
              color: t.primary),
          _Kpi('All Users', d['totalUsers'], Icons.people_outline,
              color: t.primary),
        ];
        return LayoutBuilder(builder: (_, c) {
          return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: _columns(c.maxWidth),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              mainAxisExtent: _cardExtent(context),
            ),
            itemCount: items.length,
            itemBuilder: (_, index) => _KpiCard(k: items[index]),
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
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        hoverColor: t.primary.withOpacity(.035),
        splashColor: t.primary.withOpacity(.07),
        onTap: () => showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            icon: Icon(k.icon, color: accent),
            title: Text(k.label),
            content: Text('Current platform total: ${k.value ?? 0}'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text('Close', style: TextStyle(color: t.primary)),
              ),
            ],
          ),
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: t.primary.withOpacity(.035),
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: LayoutBuilder(builder: (context, constraints) {
            final compact = constraints.maxWidth < 220;
            final iconSize = compact ? 34.0 : 40.0;
            return Row(
              children: [
                Container(
                  width: iconSize,
                  height: iconSize,
                  decoration: BoxDecoration(
                    color: t.primary.withOpacity(.07),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child:
                      Icon(k.icon, size: compact ? 18 : 20, color: t.primary),
                ),
                SizedBox(width: compact ? 8 : 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TweenAnimationBuilder<double>(
                        tween: Tween<double>(
                          begin: 0,
                          end: k.value is num
                              ? (k.value as num).toDouble()
                              : double.tryParse('${k.value}') ?? 0,
                        ),
                        duration: const Duration(milliseconds: 700),
                        curve: Curves.easeOutCubic,
                        builder: (context, value, _) => Text(
                          value.toInt().toString(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: compact ? 20 : 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -.5,
                            height: 1.05,
                            color: t.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        k.label,
                        maxLines: compact ? 2 : 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.15,
                          color: t.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!compact) ...[
                  const SizedBox(width: 4),
                  Icon(Icons.chevron_right_outlined,
                      size: 17, color: t.primary),
                ],
              ],
            );
          }),
        ),
      ),
    );
  }
}

class _SectionCard extends ConsumerWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Widget child;
  const _SectionCard(
      {required this.title,
      required this.subtitle,
      required this.icon,
      required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: t.primary.withOpacity(.035),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: t.primary.withOpacity(.055),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: t.primary, size: 19),
            ),
            const SizedBox(width: 11),
            Expanded(
                child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: t.textPrimary)),
                const SizedBox(height: 3),
                Text(subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: t.textMuted)),
              ],
            )),
          ]),
          const SizedBox(height: 14),
          SizedBox(height: 240, child: child),
        ],
      ),
    );
  }
}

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
            barTouchData: BarTouchData(
              enabled: true,
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => t.primary,
                fitInsideHorizontally: true,
                fitInsideVertically: true,
                getTooltipItem: (group, groupIndex, rod, rodIndex) {
                  final month = rows[group.x]['month']?.toString() ?? '';
                  return BarTooltipItem(
                    '$month\n${rod.toY.toInt()} new institutions',
                    const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  );
                },
              ),
            ),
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
                    final m = rows[i]['month'] as String;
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
              return BarChartGroupData(x: i, barRods: [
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
              ]);
            }),
          ),
        );
      },
    );
  }
}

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
                    final d = rows[i]['date'] as String;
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
            barTouchData: BarTouchData(
              enabled: true,
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => t.primary,
                fitInsideHorizontally: true,
                fitInsideVertically: true,
                getTooltipItem: (group, groupIndex, rod, rodIndex) {
                  final month = rows[group.x]['month']?.toString() ?? '';
                  return BarTooltipItem(
                    '$month\n${_compact(rod.toY)} collected',
                    const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  );
                },
              ),
            ),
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
                    colors: [t.primary, t.primary.withOpacity(0.58)],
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
          'PAID': t.primary,
          'PENDING': t.primary.withOpacity(.78),
          'OVERDUE': t.primary.withOpacity(.58),
          'PARTIAL': t.primary.withOpacity(.38),
        };
        return LayoutBuilder(builder: (context, constraints) {
          final chart = PieChart(
            PieChartData(
              sectionsSpace: 3,
              centerSpaceRadius: constraints.maxWidth < 360 ? 34 : 46,
              sections: rows.map((r) {
                final s = r['status'] as String;
                final c = (r['count'] as num).toDouble();
                final pct = (c / total * 100);
                return PieChartSectionData(
                  color: palette[s] ?? t.primary.withOpacity(.25),
                  value: c,
                  title: '${pct.toStringAsFixed(0)}%',
                  radius: constraints.maxWidth < 360 ? 38 : 48,
                  titleStyle: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.white),
                );
              }).toList(),
            ),
          );
          final legend = Column(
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
                        color: palette[s] ?? t.primary.withOpacity(.25),
                        borderRadius: BorderRadius.circular(3)),
                  ),
                  const SizedBox(width: 8),
                  Text('$s (${r['count']})',
                      style: TextStyle(fontSize: 11, color: t.textPrimary)),
                ]),
              );
            }).toList(),
          );
          if (constraints.maxWidth < 390) {
            return Column(
              children: [
                Expanded(child: chart),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  alignment: WrapAlignment.center,
                  children: rows.map((r) {
                    final status = r['status'] as String;
                    final statusColor =
                        palette[status] ?? t.primary.withOpacity(.25);
                    return Row(mainAxisSize: MainAxisSize.min, children: [
                      Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                              color: statusColor,
                              borderRadius: BorderRadius.circular(3))),
                      const SizedBox(width: 5),
                      Text('$status (${r['count']})',
                          style: TextStyle(fontSize: 10, color: t.textPrimary)),
                    ]);
                  }).toList(),
                ),
              ],
            );
          }
          return Row(children: [
            Expanded(child: chart),
            const SizedBox(width: 12),
            legend,
          ]);
        });
      },
    );
  }
}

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
              return LayoutBuilder(builder: (context, constraints) {
                if (constraints.maxWidth < 580) {
                  return Column(
                    children: rows.map((r) {
                      final status = (r['status'] ?? '').toString();
                      final active = status == 'ACTIVE';
                      return Column(
                        children: [
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              hoverColor: t.primary.withOpacity(.035),
                              splashColor: t.primary.withOpacity(.07),
                              onTap: () => context
                                  .push('/admin/institutions/${r['id']}'),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    vertical: 13, horizontal: 4),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(r['name'] ?? '-',
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: t.textPrimary)),
                                              const SizedBox(height: 3),
                                              Text(
                                                  '${r['code']} · ${r['type']}',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                      fontSize: 11,
                                                      color: t.textMuted)),
                                            ],
                                          ),
                                        ),
                                        Icon(Icons.arrow_forward_ios_outlined,
                                            size: 14, color: t.primary),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Wrap(
                                      spacing: 18,
                                      runSpacing: 10,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 9, vertical: 5),
                                          decoration: BoxDecoration(
                                            color: t.primary.withOpacity(
                                                active ? .10 : .055),
                                            borderRadius:
                                                BorderRadius.circular(20),
                                          ),
                                          child: Text(status,
                                              style: TextStyle(
                                                  color: t.primary,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w800)),
                                        ),
                                        _mobileReportMetric(
                                            'Students', '${r['students']}', t),
                                        _mobileReportMetric(
                                            'Teachers', '${r['teachers']}', t),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          if (r != rows.last)
                            Divider(height: 1, color: t.border.withOpacity(.7)),
                        ],
                      );
                    }).toList(),
                  );
                }

                final tableWidth =
                    constraints.maxWidth < 580 ? 580.0 : constraints.maxWidth;
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: tableWidth,
                    child: Table(
                      columnWidths: const {
                        0: FlexColumnWidth(2.4),
                        1: FlexColumnWidth(1.1),
                        2: FlexColumnWidth(0.9),
                        3: FlexColumnWidth(0.9),
                        4: FlexColumnWidth(1),
                      },
                      border: TableBorder(
                        horizontalInside:
                            BorderSide(color: t.border, width: 0.6),
                      ),
                      children: [
                        TableRow(
                          children:
                              ['School', 'Status', 'Students', 'Teachers', '']
                                  .map((h) => Padding(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 10),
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
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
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
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: t.primary
                                        .withOpacity(active ? 0.10 : 0.055),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(status,
                                      style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          color: t.primary)),
                                ),
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                child: Text('${r['students']}',
                                    style: TextStyle(
                                        fontSize: 13,
                                        color: t.textPrimary,
                                        fontWeight: FontWeight.w600)),
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                child: Text('${r['teachers']}',
                                    style: TextStyle(
                                        fontSize: 13,
                                        color: t.textPrimary,
                                        fontWeight: FontWeight.w600)),
                              ),
                              IconButton(
                                icon: Icon(Icons.arrow_forward_ios_outlined,
                                    size: 14, color: t.primary),
                                onPressed: () => context
                                    .push('/admin/institutions/${r['id']}'),
                              ),
                            ],
                          );
                        }),
                      ],
                    ),
                  ),
                );
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _mobileReportMetric(String label, String value, ThemeTokens t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label,
            style: TextStyle(
                color: t.textMuted, fontSize: 10, fontWeight: FontWeight.w500)),
        const SizedBox(height: 2),
        Text(value,
            style: TextStyle(
                color: t.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w700)),
      ],
    );
  }
}
