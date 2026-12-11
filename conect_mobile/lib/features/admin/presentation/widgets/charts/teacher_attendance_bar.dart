import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/charts_provider.dart';

class TeacherAttendanceBar extends ConsumerWidget {
  const TeacherAttendanceBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(teacherAttendanceBarProvider);

    return async.when(
      loading: () => Center(child: CircularProgressIndicator(color: t.primary)),
      error: (e, _) => Center(
        child: Text('$e', style: TextStyle(color: t.danger, fontSize: 12)),
      ),
      data: (rows) {
        if (rows.isEmpty || rows.every((r) => r.value == 0)) {
          return Center(
            child: Text('No teacher attendance yet',
                style: TextStyle(color: t.textMuted)),
          );
        }

        Color colorFor(String key) {
          switch (key) {
            case 'PRESENT':
              return t.success;
            case 'ABSENT':
              return t.danger;
            case 'LATE':
              return t.warning;
            case 'LEAVE':
              return t.secondary;
            case 'UNMARKED':
              return t.textMuted;
            default:
              return t.primary;
          }
        }

        final maxY = rows
                .map((r) => r.value)
                .reduce((a, b) => a > b ? a : b)
                .toDouble() *
            1.25;
        final safeMax = maxY == 0 ? 1.0 : maxY;

        return BarChart(
          BarChartData(
            alignment: BarChartAlignment.spaceAround,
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
                  reservedSize: 30,
                  interval: safeMax / 4,
                  getTitlesWidget: (v, _) => Text(
                    v.toInt().toString(),
                    style: TextStyle(fontSize: 9, color: t.textMuted),
                  ),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 30,
                  getTitlesWidget: (v, _) {
                    final i = v.toInt();
                    if (i < 0 || i >= rows.length) return const SizedBox();
                    return Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        rows[i].label,
                        style: TextStyle(fontSize: 9, color: t.textMuted),
                      ),
                    );
                  },
                ),
              ),
            ),
            barGroups: List.generate(rows.length, (i) {
              final r = rows[i];
              return BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: r.value.toDouble(),
                    width: 22,
                    color: colorFor(r.key),
                    borderRadius: BorderRadius.circular(4),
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
