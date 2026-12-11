import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../../core/theme/theme_tokens.dart';
import '../../../../../shared/widgets/admin/admin_ui.dart';
import '../../providers/charts_provider.dart';

class ClassComparisonWidget extends ConsumerStatefulWidget {
  final List<Map<String, dynamic>> availableClasses;
  const ClassComparisonWidget({super.key, required this.availableClasses});
  @override
  ConsumerState<ClassComparisonWidget> createState() => _State();
}

class _State extends ConsumerState<ClassComparisonWidget> {
  final List<String> _selected = [];
  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final cardBorder = Color.lerp(t.border, t.surface, 0.45) ?? t.border;
    final async = _selected.length >= 2
        ? ref.watch(classComparisonProvider(_selected))
        : null;
    return Container(
      padding: const EdgeInsets.all(AdminSpacing.lg),
      decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(AdminRadius.card),
          border: Border.all(color: cardBorder)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Compare Classes', style: AdminText.bodyStrong(t)),
        const SizedBox(height: 8),
        Wrap(
            spacing: 6,
            runSpacing: 6,
            children: widget.availableClasses.map((c) {
              final id = c['id']?.toString() ?? '';
              final label = c['label']?.toString() ?? '';
              final active = _selected.contains(id);
              return GestureDetector(
                onTap: () => setState(
                    () => active ? _selected.remove(id) : _selected.add(id)),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: active ? t.primary : t.surfaceAlt,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: active ? t.primary : cardBorder),
                  ),
                  child: Text(label,
                      style: TextStyle(
                          fontSize: 11,
                          color: active ? Colors.white : t.textPrimary,
                          fontWeight: FontWeight.w700)),
                ),
              );
            }).toList()),
        const SizedBox(height: 12),
        if (async == null)
          Text('Select 2+ classes to compare', style: AdminText.caption(t))
        else
          async.when(
            loading: () => const LinearProgressIndicator(),
            error: (e, _) => Text('$e', style: TextStyle(color: t.danger)),
            data: (rows) {
              final inr = NumberFormat.decimalPattern('en_IN');
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingTextStyle: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: t.textMuted),
                  dataTextStyle: TextStyle(fontSize: 12, color: t.textPrimary),
                  columnSpacing: 14,
                  columns: const [
                    DataColumn(label: Text('Class')),
                    DataColumn(label: Text('Students')),
                    DataColumn(label: Text('Present')),
                    DataColumn(label: Text('Att %')),
                    DataColumn(label: Text('Collected')),
                    DataColumn(label: Text('Fee %')),
                  ],
                  rows: rows
                      .map((r) => DataRow(cells: [
                            DataCell(Text(r.label)),
                            DataCell(Text('${r.total}')),
                            DataCell(Text('${r.present}')),
                            DataCell(Text('${r.attendancePercent}%',
                                style: TextStyle(
                                    color: r.attendancePercent >= 75
                                        ? t.success
                                        : t.danger))),
                            DataCell(Text('₹${inr.format(r.paid)}')),
                            DataCell(Text('${r.feePercent}%',
                                style: TextStyle(
                                    color: r.feePercent >= 75
                                        ? t.success
                                        : t.danger))),
                          ]))
                      .toList(),
                ),
              );
            },
          ),
      ]),
    );
  }
}
