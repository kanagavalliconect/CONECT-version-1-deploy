import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/teacher_performance_provider.dart';

class ClassResultAnalysisPage extends ConsumerStatefulWidget {
  const ClassResultAnalysisPage({super.key});

  @override
  ConsumerState<ClassResultAnalysisPage> createState() =>
      _ClassResultAnalysisPageState();
}

class _ClassResultAnalysisPageState
    extends ConsumerState<ClassResultAnalysisPage> {
  String _month =
      '${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}';

  Future<void> _pickMonth() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2023),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() {
        _month = '${picked.year}-${picked.month.toString().padLeft(2, '0')}';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final classResultsAsync = ref.watch(classResultsProvider);
    final monthlyAsync = ref.watch(monthlyPerformanceProvider(_month));

    return Scaffold(
      backgroundColor: t.background,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Class Result Analysis',
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: t.textPrimary)),
            const SizedBox(height: 10),
            classResultsAsync.when(
              loading: () =>
                  Center(child: CircularProgressIndicator(color: t.primary)),
              error: (e, _) =>
                  Center(child: Text('$e', style: TextStyle(color: t.danger))),
              data: (r) {
                if (r.classes.isEmpty) {
                  return _emptyCard(t, 'No classes yet');
                }
                return Column(
                  children:
                      r.classes.map((c) => _classResultCard(t, c)).toList(),
                );
              },
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: Text('Monthly Attendance',
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: t.textPrimary)),
                ),
                TextButton.icon(
                  onPressed: _pickMonth,
                  icon: Icon(Icons.calendar_month, size: 16, color: t.primary),
                  label: Text(_month,
                      style: TextStyle(
                          color: t.primary,
                          fontWeight: FontWeight.w700,
                          fontSize: 12)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            monthlyAsync.when(
              loading: () =>
                  Center(child: CircularProgressIndicator(color: t.primary)),
              error: (e, _) =>
                  Center(child: Text('$e', style: TextStyle(color: t.danger))),
              data: (r) {
                if (r.rows.isEmpty) {
                  return _emptyCard(t, 'No monthly data yet');
                }
                return Column(
                  children: r.rows.map((row) => _monthlyRow(t, row)).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _classResultCard(ThemeTokens t, c) {
    final color = c.overallPercent >= 75
        ? t.success
        : c.overallPercent >= 50
            ? t.warning
            : t.danger;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: t.border, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.class_, size: 16, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Class ${c.classLabel}',
                    style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 13.5,
                        color: t.textPrimary)),
              ),
              Text('${c.overallPercent}%',
                  style: TextStyle(
                      fontWeight: FontWeight.w900, fontSize: 14, color: color)),
            ],
          ),
          if (c.exams.isNotEmpty) ...[
            const SizedBox(height: 8),
            ...c.exams.map((e) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Expanded(
                          child: Text('- ${e.name}',
                              style: TextStyle(
                                  fontSize: 11.5, color: t.textMuted))),
                      Text('${e.averagePercent}%',
                          style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: t.textPrimary)),
                    ],
                  ),
                )),
          ],
        ],
      ),
    );
  }

  Widget _monthlyRow(ThemeTokens t, row) {
    final color = row.percent >= 75
        ? t.success
        : row.percent >= 50
            ? t.warning
            : t.danger;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: t.border, width: 1.2),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(row.name,
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                        color: t.textPrimary)),
                Text(
                  'P:${row.present} | L:${row.late} | A:${row.absent}',
                  style: TextStyle(fontSize: 10.5, color: t.textMuted),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(row.totalDays == 0 ? '—' : '${row.percent}%',
                style: TextStyle(
                    color: color, fontWeight: FontWeight.w900, fontSize: 11.5)),
          ),
        ],
      ),
    );
  }

  Widget _emptyCard(ThemeTokens t, String text) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: t.border, width: 1.2),
        ),
        child: Center(child: Text(text, style: TextStyle(color: t.textMuted))),
      );
}
