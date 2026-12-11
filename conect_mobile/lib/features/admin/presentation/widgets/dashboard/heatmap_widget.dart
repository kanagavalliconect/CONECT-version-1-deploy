import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/charts_provider.dart';

class AttendanceHeatmap extends ConsumerWidget {
  const AttendanceHeatmap({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(attendanceHeatmapProvider);
    return async.when(
      loading: () => const Center(child: LinearProgressIndicator()),
      error: (e, _) => Text('$e', style: TextStyle(color: t.danger)),
      data: (data) {
        if (data.classes.isEmpty)
          return Text('No data', style: TextStyle(color: t.textMuted));
        final cellMap = <String, int>{};
        for (final c in data.cells) {
          final classId = c['classId']?.toString() ?? '';
          final day = c['day']?.toString() ?? '';
          cellMap['${classId}__$day'] = (c['percent'] as num?)?.toInt() ?? -1;
        }
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const SizedBox(width: 80),
              ...data.days.take(15).map((d) => Container(
                    width: 18,
                    margin: const EdgeInsets.only(right: 2),
                    child: Text(d.substring(5),
                        style: TextStyle(fontSize: 7, color: t.textMuted),
                        textAlign: TextAlign.center),
                  )),
            ]),
            ...data.classes.map((c) {
              final classId = c['id']?.toString() ?? '';
              final label = c['label']?.toString() ?? '';
              return Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Row(children: [
                    SizedBox(
                        width: 80,
                        child: Text(label,
                            style:
                                TextStyle(fontSize: 9, color: t.textPrimary))),
                    ...data.days.take(15).map((d) {
                      final pct = cellMap['${classId}__$d'] ?? -1;
                      final color = pct < 0
                          ? t.surfaceAlt
                          : pct >= 90
                              ? t.success
                              : pct >= 75
                                  ? const Color(0xFF7CB342)
                                  : pct >= 50
                                      ? t.warning
                                      : t.danger;
                      return Container(
                        width: 18,
                        height: 18,
                        margin: const EdgeInsets.only(right: 2),
                        decoration: BoxDecoration(
                            color: color,
                            borderRadius: BorderRadius.circular(3)),
                        child: pct >= 0
                            ? Center(
                                child: Text('$pct',
                                    style: TextStyle(
                                        fontSize: 6,
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800)))
                            : null,
                      );
                    }),
                  ]));
            }),
          ]),
        );
      },
    );
  }
}
