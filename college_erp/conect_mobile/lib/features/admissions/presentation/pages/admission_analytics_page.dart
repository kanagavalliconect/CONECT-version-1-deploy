import 'dart:ui';
import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../reports/data/report_pdf_export.dart';
import '../../data/admissions_repository.dart';
import '../../data/models/admission_model.dart';

class AdmissionAnalyticsPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const AdmissionAnalyticsPage({super.key, this.collegeId});

  @override
  ConsumerState<AdmissionAnalyticsPage> createState() => _AdmissionAnalyticsPageState();
}

class _AdmissionAnalyticsPageState extends ConsumerState<AdmissionAnalyticsPage> {
  String get _college =>
      widget.collegeId ?? ref.read(authProvider).user?.collegeId ?? '';

  AdmissionGenderStats? _genderStats;
  AdmissionReport? _report;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final repo = admissionsRepositoryProvider;
      final override = _college.isEmpty ? null : _college;
      final genderStats = await repo.genderStats(overrideCollegeId: override);
      final report = await repo.report(
        academicYearId: genderStats.academicYearId,
        overrideCollegeId: override,
      );
      if (mounted) {
        setState(() {
          _genderStats = genderStats;
          _report = report;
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

  String _moneyOrCount(num v) => v.toInt().toString();

  Color _maleColor = const Color(0xFF3B82F6);
  Color _femaleColor = const Color(0xFFEC4899);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        title: const Text('Admission Analytics', style: TextStyle(fontWeight: FontWeight.bold)),
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: _loading
                ? null
                : () => _confirmExportPdf(context),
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
                padding: EdgeInsets.fromLTRB(
                  16, 16, 16, 16 + MediaQuery.of(context).padding.bottom,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _headerCard(),
                    const SizedBox(height: 16),
                    _chartCard(),
                    const SizedBox(height: 16),
                    _summaryCards(),
                    const SizedBox(height: 16),
                    _reportTable(),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _headerCard() {
    final s = _genderStats;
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
              const Icon(Icons.school_rounded, color: Colors.white, size: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Admission Analytics',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w900)),
                    const SizedBox(height: 3),
                    Text('Gender-wise distribution | ${s?.academicYear ?? 'Current Year'}',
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
    final s = _genderStats;
    final male = s?.male ?? 0;
    final female = s?.female ?? 0;
    final other = s?.other ?? 0;
    final total = male + female + other;
    final maxVal = [male, female, other].reduce((a, b) => a > b ? a : b);
    final peak = maxVal <= 0 ? 1 : maxVal.toDouble() * 1.25;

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
          const Text('Gender Distribution',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary)),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 200,
            child: CustomPaint(
              painter: _GenderBarChartPainter(
                male: male.toDouble(),
                female: female.toDouble(),
                other: other.toDouble(),
                peak: peak.toDouble(),
                total: total,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _legendItem('Male', _maleColor, male, total),
              const SizedBox(width: 24),
              _legendItem('Female', _femaleColor, female, total),
              if (other > 0) ...[
                const SizedBox(width: 24),
                _legendItem('Other', AppColors.textMuted, other, total),
              ],
            ],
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
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
        ),
        const SizedBox(height: 4),
        Text(label,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
        Text('$pct%',
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: color)),
      ],
    );
  }

  Widget _summaryCards() {
    final s = _genderStats;
    final total = s?.total ?? 0;
    final male = s?.male ?? 0;
    final female = s?.female ?? 0;

    return Row(
      children: [
        _summaryCard('Total Admissions', '$total', AppColors.primary, Icons.groups_rounded),
        const SizedBox(width: 12),
        _summaryCard('Male', '$male', _maleColor, Icons.male_rounded),
        const SizedBox(width: 12),
        _summaryCard('Female', '$female', _femaleColor, Icons.female_rounded),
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
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withOpacity(0.04),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 17),
            ),
            const SizedBox(height: 10),
            Text(value,
                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: AppColors.textPrimary)),
            const SizedBox(height: 2),
            Text(label,
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
          ],
        ),
      ),
    );
  }

  Widget _reportTable() {
    final rows = _report?.rows ?? [];
    if (rows.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: const Center(
          child: Text('No admission records found',
              style: TextStyle(fontSize: 13, color: AppColors.textMuted)),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Admission Records',
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary)),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(AppColors.primary),
              headingTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
              columns: const [
                DataColumn(label: Text('Application No')),
                DataColumn(label: Text('Student Name')),
                DataColumn(label: Text('Gender')),
                DataColumn(label: Text('Admission Date')),
                DataColumn(label: Text('Course Name')),
                DataColumn(label: Text('Status')),
              ],
              rows: rows.asMap().entries.map((e) {
                final r = e.value;
                final genderColor = r.gender == 'MALE' ? _maleColor : (r.gender == 'FEMALE' ? _femaleColor : AppColors.textMuted);
                return DataRow(
                  color: WidgetStateProperty.all(e.key.isEven ? Colors.white : AppColors.primaryLight),
                  cells: [
                    DataCell(Text(r.applicationNo, style: const TextStyle(fontWeight: FontWeight.w600))),
                    DataCell(Text(r.studentName)),
                    DataCell(Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: genderColor.withOpacity(0.12), borderRadius: BorderRadius.circular(20)),
                      child: Text(r.gender, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: genderColor)),
                    )),
                    DataCell(Text(r.admissionDate)),
                    DataCell(Text(r.courseName)),
                    DataCell(Text(r.status)),
                  ],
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
        content: Text('Download "Admission Report" as PDF?'),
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
    final s = _genderStats;
    final rows = _report?.rows ?? [];
    final messenger = ScaffoldMessenger.of(context);

    try {
      final collegeName = ref.read(authProvider).user?.collegeName ?? 'College';
      await exportReportPdf(
        filename: 'admission_report',
        title: 'Admission Report',
        subtitle: 'Gender-wise Analytics | ${s?.academicYear ?? 'Current Year'}',
        headers: ['Application No', 'Student Name', 'Gender', 'Admission Date', 'Course Name', 'Status'],
        rows: rows.map((r) => [
          r.applicationNo,
          r.studentName,
          r.gender,
          r.admissionDate,
          r.courseName,
          r.status,
        ]).toList(),
        collegeName: collegeName,
        academicYear: s?.academicYear ?? '2026-27',
      );
      messenger.showSnackBar(const SnackBar(content: Text('Admission report exported as PDF')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Export failed: $e')));
    }
  }
}

class _GenderBarChartPainter extends CustomPainter {
  final double male;
  final double female;
  final double other;
  final double peak;
  final int total;

  _GenderBarChartPainter({
    required this.male,
    required this.female,
    required this.other,
    required this.peak,
    required this.total,
  });

  static const Color _male = Color(0xFF3B82F6);
  static const Color _female = Color(0xFFEC4899);
  static const Color _other = Color(0xFF6B7280);
  static const Color _grid = Color(0xFFE5E7EB);

  @override
  void paint(Canvas canvas, Size size) {
    const left = 56.0, right = 16.0, top = 16.0, bottom = 44.0;
    final w = size.width - left - right;
    final h = size.height - top - bottom;
    if (w <= 0 || h <= 0) return;

    final gridPaint = Paint()..color = _grid..strokeWidth = 1;
    const labelStyle = TextStyle(color: Color(0xFF6B7280), fontSize: 10, fontWeight: FontWeight.w600);

    for (var g = 0; g <= 4; g++) {
      final frac = g / 4;
      final y = top + h * frac;
      canvas.drawLine(Offset(left, y), Offset(left + w, y), gridPaint);
    }

    final slots = [male, female, other];
    final colors = [_male, _female, _other];
    final slotW = w / slots.length;

    for (var i = 0; i < slots.length; i++) {
      final cx = left + slotW * i + slotW / 2;
      final barH = (slots[i] / peak) * h;
      final rect = Rect.fromLTWH(cx - slotW * 0.35, top + h - barH, slotW * 0.7, barH);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(barH / 2)),
        Paint()..color = colors[i],
      );
    }
  }

  @override
  bool shouldRepaint(covariant _GenderBarChartPainter oldDelegate) =>
      oldDelegate.male != male ||
      oldDelegate.female != female ||
      oldDelegate.other != other ||
      oldDelegate.peak != peak;
}
