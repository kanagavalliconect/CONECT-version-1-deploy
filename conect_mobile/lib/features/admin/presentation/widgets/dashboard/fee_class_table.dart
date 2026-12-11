import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../../core/theme/theme_tokens.dart';
import '../../data/models/dashboard_v3_models.dart';

class FeeClassTable extends ConsumerWidget {
  final List<FeeClassRow> rows;
  const FeeClassTable({super.key, required this.rows});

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
    final inr = NumberFormat.decimalPattern('en_IN');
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
              fontSize: 11, fontWeight: FontWeight.w800, color: t.textMuted),
          dataTextStyle: TextStyle(fontSize: 12, color: t.textPrimary),
          horizontalMargin: 12,
          columnSpacing: 16,
          columns: const [
            DataColumn(label: Text('Class')),
            DataColumn(label: Text('Students'), numeric: true),
            DataColumn(label: Text('Paid'), numeric: true),
            DataColumn(label: Text('Partial'), numeric: true),
            DataColumn(label: Text('Not Paid'), numeric: true),
            DataColumn(label: Text('Expected'), numeric: true),
            DataColumn(label: Text('Collected'), numeric: true),
            DataColumn(label: Text('Pending'), numeric: true),
            DataColumn(label: Text('%')),
          ],
          rows: rows.map((r) {
            return DataRow(
              onSelectChanged: (_) => context.push(
                '/admin/fees/by-class/${r.classRoomId}'
                '?label=${r.className}-${r.section}',
              ),
              cells: [
                DataCell(Text('${r.className}-${r.section}',
                    style: const TextStyle(fontWeight: FontWeight.w700))),
                DataCell(Text('${r.totalStudents}')),
                DataCell(Text('${r.fullyPaid}',
                    style: TextStyle(
                        color: t.success, fontWeight: FontWeight.w700))),
                DataCell(Text('${r.partiallyPaid}',
                    style: TextStyle(
                        color: t.warning, fontWeight: FontWeight.w700))),
                DataCell(Text('${r.notPaid}',
                    style: TextStyle(
                        color: t.danger, fontWeight: FontWeight.w700))),
                DataCell(Text('₹${inr.format(r.expected)}')),
                DataCell(Text('₹${inr.format(r.collected)}',
                    style: TextStyle(color: t.success))),
                DataCell(Text('₹${inr.format(r.pending)}',
                    style: TextStyle(color: t.warning))),
                DataCell(_Pct(percent: r.collectionPercent, t: t)),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }
}

class _Pct extends StatelessWidget {
  final int percent;
  final ThemeTokens t;
  const _Pct({required this.percent, required this.t});
  @override
  Widget build(BuildContext context) {
    final tone = percent >= 75
        ? t.success
        : percent >= 50
            ? t.warning
            : t.danger;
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
