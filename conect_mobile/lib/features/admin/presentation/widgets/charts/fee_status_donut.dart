import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/charts_provider.dart';

class FeeStatusDonutChart extends ConsumerWidget {
  const FeeStatusDonutChart({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(feeStatusDonutProvider);

    return async.when(
      loading: () => Center(child: CircularProgressIndicator(color: t.primary)),
      error: (e, _) => Center(
        child: Text('$e', style: TextStyle(color: t.danger, fontSize: 12)),
      ),
      data: (rows) {
        final total = rows.fold<int>(0, (s, r) => s + r.value);
        if (total == 0) {
          return Center(
            child: Text('No fee records', style: TextStyle(color: t.textMuted)),
          );
        }

        // Real palette keyed off the backend `key` field.
        Color colorFor(String key) {
          switch (key) {
            case 'PAID':
              return const Color(0xFF2E7D32);
            case 'PARTIAL':
              return const Color(0xFFED6C02);
            case 'UNPAID':
              return const Color(0xFFC62828);
            default:
              return t.textMuted;
          }
        }

        return Row(
          children: [
            Expanded(
              child: PieChart(
                PieChartData(
                  sectionsSpace: 3,
                  centerSpaceRadius: 46,
                  sections: rows.map((r) {
                    final pct = (r.value / total * 100);
                    return PieChartSectionData(
                      color: colorFor(r.key),
                      value: r.value.toDouble(),
                      title: '${pct.toStringAsFixed(0)}%',
                      radius: 46,
                      titleStyle: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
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
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: colorFor(r.key),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${r.label} (${r.value})',
                        style: TextStyle(fontSize: 11, color: t.textPrimary),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
        );
      },
    );
  }
}
