import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/charts_provider.dart';

class AttendanceDonutChart extends ConsumerWidget {
  const AttendanceDonutChart({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(attendanceDonutProvider);
    return async.when(
      loading: () => Center(child: CircularProgressIndicator(color: t.primary)),
      error: (e, _) => Text('$e', style: TextStyle(color: t.danger)),
      data: (rows) {
        final total = rows.fold<int>(0, (s, r) => s + r.value);
        if (total == 0)
          return Center(
              child: Text('No attendance yet',
                  style: TextStyle(color: t.textMuted)));
        const colors = {
          'PRESENT': Color(0xFF2E7D32),
          'ABSENT': Color(0xFFC62828),
          'LATE': Color(0xFFED6C02),
          'LEAVE': Color(0xFF3478F6),
          'HALF_DAY': Color(0xFF8B5CF6),
          'UNMARKED': Color(0xFF9E9E9E),
        };
        return Row(children: [
          Expanded(
              child: PieChart(PieChartData(
                  sectionsSpace: 3,
                  centerSpaceRadius: 46,
                  sections: rows.map((r) {
                    final pct = (r.value / total * 100);
                    return PieChartSectionData(
                      color: colors[r.key] ?? t.textMuted,
                      value: r.value.toDouble(),
                      title: '${pct.toStringAsFixed(0)}%',
                      radius: 46,
                      titleStyle: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: Colors.white),
                    );
                  }).toList()))),
          const SizedBox(width: 12),
          Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: rows
                  .map((r) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(children: [
                          Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                  color: colors[r.key] ?? t.textMuted,
                                  borderRadius: BorderRadius.circular(3))),
                          const SizedBox(width: 6),
                          Text('${r.label} (${r.value})',
                              style: TextStyle(
                                  fontSize: 11, color: t.textPrimary)),
                        ]),
                      ))
                  .toList()),
        ]);
      },
    );
  }
}
