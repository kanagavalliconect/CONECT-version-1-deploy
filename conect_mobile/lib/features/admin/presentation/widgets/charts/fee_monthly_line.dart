import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/charts_provider.dart';

class FeeMonthlyLine extends ConsumerWidget {
  const FeeMonthlyLine({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(feeMonthlyProvider);

    return async.when(
      loading: () => Center(child: CircularProgressIndicator(color: t.primary)),
      error: (e, _) => Center(
        child: Text('$e', style: TextStyle(color: t.danger, fontSize: 12)),
      ),
      data: (rows) {
        if (rows.isEmpty || rows.every((r) => r.collected == 0)) {
          return Center(
            child: Text('No collection data yet',
                style: TextStyle(color: t.textMuted)),
          );
        }

        final maxY = rows
                .map((r) => r.collected)
                .reduce((a, b) => a > b ? a : b)
                .toDouble() *
            1.2;
        final safeMax = maxY == 0 ? 1.0 : maxY;
        final spots = List.generate(
          rows.length,
          (i) => FlSpot(i.toDouble(), rows[i].collected.toDouble()),
        );

        return LineChart(
          LineChartData(
            minY: 0,
            maxY: safeMax,
            borderData: FlBorderData(show: false),
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: safeMax / 4,
              getDrawingHorizontalLine: (_) =>
                  FlLine(color: t.border, strokeWidth: 1),
            ),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 44,
                  interval: safeMax / 4,
                  getTitlesWidget: (v, _) => Text(
                    _compact(v),
                    style: TextStyle(fontSize: 9, color: t.textMuted),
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
                    return Text(
                      _monthLabel(rows[i].month),
                      style: TextStyle(fontSize: 9, color: t.textMuted),
                    );
                  },
                ),
              ),
            ),
            lineBarsData: [
              LineChartBarData(
                spots: spots,
                isCurved: true,
                color: t.success,
                barWidth: 2.5,
                dotData: const FlDotData(show: false),
                belowBarData: BarAreaData(
                  show: true,
                  gradient: LinearGradient(
                    colors: [
                      t.success.withOpacity(0.28),
                      t.success.withOpacity(0.02),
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

  static String _monthLabel(String ym) {
    final parts = ym.split('-');
    if (parts.length != 2) return ym;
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
      'Dec',
    ];
    final m = int.tryParse(parts[1]) ?? 1;
    final y = parts[0].length >= 2 ? parts[0].substring(2) : parts[0];
    return '${names[(m - 1).clamp(0, 11)]} $y';
  }

  static String _compact(num v) {
    if (v >= 10000000) return '${(v / 10000000).toStringAsFixed(1)}Cr';
    if (v >= 100000) return '${(v / 100000).toStringAsFixed(1)}L';
    if (v >= 1000) return '${(v / 1000).toStringAsFixed(0)}K';
    return v.toInt().toString();
  }
}
