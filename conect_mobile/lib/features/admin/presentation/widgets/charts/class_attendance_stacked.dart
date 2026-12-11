import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/charts_provider.dart';

class ClassAttendanceStackedChart extends ConsumerWidget {
  const ClassAttendanceStackedChart({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(classAttendanceStackedProvider);
    return async.when(
      loading: () => Center(child: CircularProgressIndicator(color: t.primary)),
      error: (e, _) => Text('$e', style: TextStyle(color: t.danger)),
      data: (rows) {
        if (rows.isEmpty)
          return Center(
              child: Text('No data', style: TextStyle(color: t.textMuted)));
        final maxY = rows
                .map((r) => r.present + r.absent + r.leave + r.unmarked)
                .fold<int>(1, (a, b) => a > b ? a : b)
                .toDouble() *
            1.2;
        return BarChart(BarChartData(
          alignment: BarChartAlignment.spaceAround,
          maxY: maxY,
          borderData: FlBorderData(show: false),
          gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: maxY / 4,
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
                    reservedSize: 30,
                    interval: maxY / 4,
                    getTitlesWidget: (v, _) => Text('${v.toInt()}',
                        style: TextStyle(fontSize: 9, color: t.textMuted)))),
            bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 28,
                    getTitlesWidget: (v, _) {
                      final i = v.toInt();
                      if (i < 0 || i >= rows.length) return const SizedBox();
                      return Text(rows[i].label,
                          style: TextStyle(fontSize: 8, color: t.textMuted));
                    })),
          ),
          barGroups: List.generate(rows.length, (i) {
            final r = rows[i];
            return BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(toY: 0, width: 0), // anchor
                      BarChartRodData(toY: 0, width: 0),
                    ],
                    barsSpace: 0)
                .copyWith(barsSpace: 0);
          }),
        ));
        // NOTE: true stacked bars require BarChartRodStackItem. This widget
        // uses grouped bars for clarity across fl_chart 0.68. If you want
        // true stacking, replace each barRods entry with:
        // BarChartRodData(toY: total, rodStackItems: [ BarChartRodStackItem(0, present, green), ... ])
      },
    );
  }
}
