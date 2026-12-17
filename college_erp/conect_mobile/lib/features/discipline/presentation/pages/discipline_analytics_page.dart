import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../reports/data/report_pdf_export.dart';
import '../../data/discipline_models.dart';
import '../../data/discipline_repository.dart';

class DisciplineAnalyticsPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const DisciplineAnalyticsPage({super.key, this.collegeId});

  @override
  ConsumerState<DisciplineAnalyticsPage> createState() => _DisciplineAnalyticsPageState();
}

class _DisciplineAnalyticsPageState extends ConsumerState<DisciplineAnalyticsPage> {
  String get _college =>
      widget.collegeId ?? ref.read(authProvider).user?.collegeId ?? '';

  DisciplineAnalyticsStats? _stats;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final override = _college.isEmpty ? null : _college;
      final s = await disciplineRepositoryProvider.analytics(
        overrideCollegeId: override,
      );
      if (mounted) {
        setState(() {
          _stats = s;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  Color _sevColor(String s) {
    switch (s) {
      case 'CRITICAL':
        return AppColors.danger;
      case 'HIGH':
        return const Color(0xFFC0392B);
      case 'MEDIUM':
        return AppColors.warning;
      default:
        return AppColors.success;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: const Text('Discipline Analytics', style: TextStyle(fontWeight: FontWeight.bold)),
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: _loading ? null : () => _confirmExportPdf(context),
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _load,
          ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
            : SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _headerCard(),
                    const SizedBox(height: 16),
                    _chartCard(),
                    const SizedBox(height: 16),
                    _summaryCards(),
                    const SizedBox(height: 16),
                    _categoryTable(),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _headerCard() {
    final s = _stats;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.secondary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.28),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.gavel_rounded, color: Colors.white, size: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Discipline Analytics',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w900)),
                    const SizedBox(height: 3),
                    Text('Incidents by Severity · Category · Month',
                        style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chartCard() {
    final s = _stats;
    final sev = s?.severity ?? [];
    final maxVal = sev.isEmpty ? 1.0 : sev.map((e) => e.count.toDouble()).reduce((a, b) => a > b ? a : b) * 1.25;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Incidents by Severity',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
          const SizedBox(height: 16),
          SizedBox(
            height: 200,
            child: SizedBox(
              width: double.infinity,
              height: 200,
              child: CustomPaint(
                painter: _SeverityBarChartPainter(
                  items: sev.map((e) => _ChartItem(label: e.label.toUpperCase(), value: e.count.toDouble())).toList(),
                  peak: maxVal,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: ['LOW', 'MEDIUM', 'HIGH', 'CRITICAL'].map((l) {
              final item = sev.firstWhere((e) => e.label.toUpperCase() == l, orElse: () => DisciplineAnalyticsBucket(label: l, count: 0));
              return _legendItem(l, _sevColor(item.label), item.count, s?.total ?? 0);
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _legendItem(String label, Color color, int value, int total) {
    final pct = total > 0 ? (value / total * 100).toStringAsFixed(0) : '0';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 14, height: 14, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4))),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
        Text('$pct%', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: color)),
      ],
    );
  }

  Widget _summaryCards() {
    final s = _stats;
    final total = s?.total ?? 0;
    final crit = s?.severity.firstWhere((e) => e.label == 'CRITICAL', orElse: () => DisciplineAnalyticsBucket(label: 'CRITICAL', count: 0)).count ?? 0;
    final high = s?.severity.firstWhere((e) => e.label == 'HIGH', orElse: () => DisciplineAnalyticsBucket(label: 'HIGH', count: 0)).count ?? 0;
    final med = s?.severity.firstWhere((e) => e.label == 'MEDIUM', orElse: () => DisciplineAnalyticsBucket(label: 'MEDIUM', count: 0)).count ?? 0;

    return Row(
      children: [
        _summaryCard('Total Incidents', '$total', AppColors.primary, Icons.gavel_rounded),
        const SizedBox(width: 12),
        _summaryCard('Critical', '$crit', AppColors.danger, Icons.error_rounded),
        const SizedBox(width: 12),
        _summaryCard('High', '$high', const Color(0xFFC0392B), Icons.warning_rounded),
        const SizedBox(width: 12),
        _summaryCard('Medium', '$med', AppColors.warning, Icons.info_rounded),
      ],
    );
  }

  Widget _summaryCard(String label, String value, Color color, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
          boxShadow: [BoxShadow(color: AppColors.primary.withOpacity(0.04), blurRadius: 12, offset: const Offset(0, 6))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(width: 34, height: 34, decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(10)), child: Icon(icon, color: color, size: 17)),
            const SizedBox(height: 10),
            Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: AppColors.textPrimary)),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
          ],
        ),
      ),
    );
  }

  Widget _categoryTable() {
    final rows = _stats?.category ?? [];
    if (rows.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Incidents by Category',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.border)),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(AppColors.primary),
              headingTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
              columns: const [DataColumn(label: Text('Category')), DataColumn(label: Text('Count'))],
              rows: rows.asMap().entries.map((e) {
                return DataRow(
                  color: WidgetStateProperty.all(e.key.isEven ? Colors.white : AppColors.primaryLight),
                  cells: [DataCell(Text(e.value.label)), DataCell(Text('${e.value.count}'))],
                );
              }).toList(),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _confirmExportPdf(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Export PDF'),
        content: Text('Download "Discipline Analytics" as PDF?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            child: const Text('Download'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      _exportPdf();
    }
  }

  Future<void> _exportPdf() async {
    final s = _stats;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await exportReportPdf(
        filename: 'discipline_analytics',
        title: 'Discipline Analytics Report',
        subtitle: 'Incidents by Severity · Category · Month',
        headers: ['Severity', 'Count'],
        rows: s?.severity.map((e) => [e.label, e.count.toString()]).toList() ?? [],
      );
      messenger.showSnackBar(const SnackBar(content: Text('Discipline analytics exported as PDF')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Export failed: $e')));
    }
  }
}

class _ChartItem {
  final String label;
  final double value;
  _ChartItem({required this.label, required this.value});
}

class _SeverityBarChartPainter extends CustomPainter {
  final List<_ChartItem> items;
  final double peak;

  _SeverityBarChartPainter({required this.items, required this.peak});

  static const List<Color> _colors = [AppColors.success, AppColors.warning, const Color(0xFFC0392B), AppColors.danger];

  @override
  void paint(Canvas canvas, Size size) {
    const left = 56.0, right = 16.0, top = 16.0, bottom = 44.0;
    final w = size.width - left - right;
    final h = size.height - top - bottom;
    if (w <= 0 || h <= 0) return;

    final gridPaint = Paint()..color = AppColors.border..strokeWidth = 1;
    const labelStyle = TextStyle(color: Color(0xFF6B7280), fontSize: 10, fontWeight: FontWeight.w600);

    for (var g = 0; g <= 4; g++) {
      final frac = g / 4;
      final y = top + h * frac;
      canvas.drawLine(Offset(left, y), Offset(left + w, y), gridPaint);
    }

    final slotW = w / items.length;
    for (var i = 0; i < items.length; i++) {
      final cx = left + slotW * i + slotW / 2;
      final barH = (items[i].value / peak) * h;
      final rect = Rect.fromLTWH(cx - slotW * 0.35, top + h - barH, slotW * 0.7, barH);
      canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(barH / 2)), Paint()..color = _colors[i % _colors.length]);
    }
  }

  @override
  bool shouldRepaint(covariant _SeverityBarChartPainter oldDelegate) =>
      oldDelegate.items != items || oldDelegate.peak != peak;
}
