import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/charts_provider.dart';

class AttendanceTrendLine extends ConsumerWidget {
  const AttendanceTrendLine({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(attendanceTrendProvider);
    return async.when(
      loading: () => Center(child: CircularProgressIndicator(color: t.primary)),
      error: (e, _) => Text('$e', style: TextStyle(color: t.danger)),
      data: (rows) {
        if (rows.isEmpty)
          return Center(
              child: Text('No data', style: TextStyle(color: t.textMuted)));
        final spots = List.generate(rows.length,
            (i) => FlSpot(i.toDouble(), rows[i].percent.toDouble()));
        return LineChart(LineChartData(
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
                        style: TextStyle(fontSize: 9, color: t.textMuted)))),
            bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 24,
                    interval: (rows.length / 5).clamp(1, 20).toDouble(),
                    getTitlesWidget: (v, _) {
                      final i = v.toInt();
                      if (i < 0 || i >= rows.length) return const SizedBox();
                      return Text(rows[i].date.substring(5),
                          style: TextStyle(fontSize: 8, color: t.textMuted));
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
                  gradient: LinearGradient(colors: [
                    t.primary.withOpacity(0.25),
                    t.primary.withOpacity(0.02)
                  ], begin: Alignment.topCenter, end: Alignment.bottomCenter)),
            ),
          ],
        ));
      },
    );
  }
}
