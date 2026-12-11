import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../../core/theme/theme_tokens.dart';
import '../../data/models/dashboard_v3_models.dart';

class ClassWiseTable extends ConsumerWidget {
  final List<ClassWiseRow> rows;
  const ClassWiseTable({super.key, required this.rows});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final cardBorder = Color.lerp(t.border, t.surface, 0.45) ?? t.border;
    if (rows.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: cardBorder),
        ),
        child: Text('No classes configured yet',
            style: TextStyle(color: t.textMuted, fontSize: 12)),
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cardBorder),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingTextStyle: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: t.textMuted,
          ),
          dataTextStyle: TextStyle(fontSize: 12, color: t.textPrimary),
          horizontalMargin: 12,
          columnSpacing: 16,
          columns: const [
            DataColumn(label: Text('Class')),
            DataColumn(label: Text('Total'), numeric: true),
            DataColumn(label: Text('Boys'), numeric: true),
            DataColumn(label: Text('Girls'), numeric: true),
            DataColumn(label: Text('Present'), numeric: true),
            DataColumn(label: Text('Absent'), numeric: true),
            DataColumn(label: Text('Unmarked'), numeric: true),
            DataColumn(label: Text('Attendance')),
          ],
          rows: rows.map((r) {
            final highAbsent = r.attendancePercent < 75 && r.total > 0;
            return DataRow(
              onSelectChanged: (_) => context.push(
                '/admin/attendance/class/${r.classRoomId}'
                '?date=${DateTime.now().toIso8601String().split('T').first}',
              ),
              cells: [
                DataCell(Text('${r.className}-${r.section}',
                    style: TextStyle(
                        fontWeight: FontWeight.w700, color: t.textPrimary))),
                DataCell(Text('${r.total}')),
                DataCell(Text('${r.boys}')),
                DataCell(Text('${r.girls}')),
                DataCell(Text('${r.present}',
                    style: TextStyle(
                        color: t.success, fontWeight: FontWeight.w700))),
                DataCell(Text('${r.absent}',
                    style: TextStyle(
                        color: highAbsent ? t.danger : t.textPrimary,
                        fontWeight:
                            highAbsent ? FontWeight.w800 : FontWeight.w500))),
                DataCell(Text('${r.unmarked}',
                    style: TextStyle(color: t.textMuted))),
                DataCell(_PctBadge(
                  percent: r.attendancePercent,
                  t: t,
                  warnBelow: 75,
                )),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }
}

class _PctBadge extends StatelessWidget {
  final int percent;
  final int warnBelow;
  final ThemeTokens t;
  const _PctBadge(
      {required this.percent, required this.t, this.warnBelow = 75});

  @override
  Widget build(BuildContext context) {
    final tone = percent >= warnBelow ? t.success : t.danger;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: tone.withOpacity(0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text('$percent%',
          style: TextStyle(
              fontSize: 11, fontWeight: FontWeight.w800, color: tone)),
    );
  }
}
