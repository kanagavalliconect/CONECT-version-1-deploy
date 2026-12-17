import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import 'advance_payment_report_page.dart';
import 'concession_scholarship_report_page.dart';
import 'date_wise_transaction_report_page.dart';
import 'fee_collection_report_page.dart';
import 'individual_student_fee_statement_page.dart';
import 'pending_fees_report_page.dart';
import 'refund_report_page.dart';
import 'student_wise_fee_report_page.dart';
import '../../data/fees_export.dart';
import '../../data/fees_models.dart';
import '../fees_providers.dart';

// ═══════════════════════════════════════════════════════════════════════════
//  REPORTS PAGE — real data via FeesRepository.
//  Collection analytics with period selector, summary, hand-drawn bar chart,
//  department donut and export actions.
// ═══════════════════════════════════════════════════════════════════════════

class _C {
  static const Color primary = AppColors.primary;
  static const Color primaryDark = AppColors.secondary;
  static const Color primaryLight = AppColors.surfaceAlt;
  static const Color background = Color(0xFFFAF9FC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color success = Color(0xFF16834A);
  static const Color warning = Color(0xFFF59E0B);
  static const Color textPrimary = Color(0xFF1F1420);
  static const Color textMuted = Color(0xFF6B6472);
  static const Color border = Color(0xFFECE7EE);
  static const LinearGradient gradient = LinearGradient(
    colors: [primary, primaryDark],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

Color _hexColor(String hex, Color fallback) {
  final cleaned = hex.replaceFirst('#', '').trim();
  if (cleaned.length != 6) return fallback;
  final value = int.tryParse(cleaned, radix: 16);
  if (value == null) return fallback;
  return Color(0xFF000000 | value);
}

class FeesReportsPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const FeesReportsPage({super.key, this.collegeId});

  @override
  ConsumerState<FeesReportsPage> createState() => _FeesReportsPageState();
}

class _FeesReportsPageState extends ConsumerState<FeesReportsPage> {
  String _period = 'This Year';

  String get _college =>
      widget.collegeId ?? ref.read(authProvider).user?.collegeId ?? '';

  String _money(double v) {
    if (v >= 100000) return '₹${(v / 100000).toStringAsFixed(2)} L';
    final digits = v.round().toString();
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
      buf.write(digits[i]);
    }
    return '₹$buf';
  }

  @override
  Widget build(BuildContext context) {
    final reportAsync = ref.watch(feesReportsProvider((
      collegeId: _college,
      period: _period,
      academicYear: ref.watch(feesAcademicYearProvider),
    )));

    return Scaffold(
      backgroundColor: _C.background,
      body: SafeArea(
        child: reportAsync.when(
          loading: () => const Center(
              child: CircularProgressIndicator(color: _C.primary)),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline_rounded,
                      color: _C.primary, size: 48),
                  const SizedBox(height: 14),
                  Text(e.toString().replaceFirst('Exception: ', ''),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: _C.textPrimary)),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () => ref.invalidate(feesReportsProvider((
                          collegeId: _college,
                          period: _period,
                          academicYear: ref.read(feesAcademicYearProvider),
                        ))),
                    style: FilledButton.styleFrom(backgroundColor: _C.primary),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
          data: (report) => ListView(
            padding: EdgeInsets.only(
              bottom: 16 + MediaQuery.of(context).padding.bottom,
            ),
            children: [
              _header(),
              _periodSelector(),
              _summaryCards(report.summary),
              _barChartCard(report),
              _deptBreakdownCard(report.departments),
              _reportsGrid(),
              _exportRow(report),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(8, 10, 16, 18),
      decoration: BoxDecoration(
        gradient: _C.gradient,
        borderRadius:
            const BorderRadius.vertical(bottom: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: _C.primary.withOpacity(0.28),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          ),
          const SizedBox(width: 4),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Reports',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900)),
                SizedBox(height: 3),
                Text('Collection Analytics & Insights',
                    style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.16),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.bar_chart_rounded,
                color: Colors.white, size: 24),
          ),
        ],
      ),
    );
  }

  Widget _periodSelector() {
    const periods = ['This Month', 'This Term', 'This Year'];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: _C.primaryLight,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            for (final p in periods) _periodTab(p),
          ],
        ),
      ),
    );
  }

  Widget _periodTab(String label) {
    final selected = _period == label;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _period = label),
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? _C.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Center(
            child: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                    color: selected ? Colors.white : _C.primary)),
          ),
        ),
      ),
    );
  }

  Widget _summaryCards(ReportSummary s) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        children: [
          Row(
            children: [
              _summaryCard('Total Collected', _money(s.totalCollected), _C.success,
                  Icons.account_balance_wallet_rounded),
              const SizedBox(width: 12),
              _summaryCard('Best Period', _money(s.best), _C.primary,
                  Icons.trending_up_rounded),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _summaryCard('Average / Period', _money(s.average), _C.warning,
                  Icons.show_chart_rounded),
              const SizedBox(width: 12),
              _summaryCard('Periods', '${s.periods}', _C.textMuted,
                  Icons.calendar_view_month_rounded),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summaryCard(
      String label, String value, Color color, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _C.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _C.border),
          boxShadow: [
            BoxShadow(
              color: _C.primary.withOpacity(0.04),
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
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    color: _C.textPrimary)),
            const SizedBox(height: 2),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: _C.textMuted)),
          ],
        ),
      ),
    );
  }

  Widget _barChartCard(FeesReport report) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: _C.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _C.border),
          boxShadow: [
            BoxShadow(
              color: _C.primary.withOpacity(0.05),
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Collection Trend',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: _C.textPrimary)),
            const SizedBox(height: 4),
            Text('${report.period} · ${report.points.length} periods',
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _C.textMuted)),
            const SizedBox(height: 16),
            SizedBox(
              height: 220,
              child: CustomPaint(
                size: Size.infinite,
                painter: _BarChartPainter(points: report.points),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _deptBreakdownCard(List<DeptShare> depts) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: _C.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _C.border),
          boxShadow: [
            BoxShadow(
              color: _C.primary.withOpacity(0.05),
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Department-wise Share',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: _C.textPrimary)),
            const SizedBox(height: 16),
            if (depts.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: Text('No fee data yet',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _C.textMuted)),
                ),
              )
            else
              Row(
                children: [
                  SizedBox(
                    width: 120,
                    height: 120,
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: _DonutPainter(depts),
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      children: [
                        for (final d in depts)
                          _legendRow(
                              d.name, _hexColor(d.color, _C.primary), d.percent),
                      ],
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _legendRow(String name, Color color, double percent) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _C.textPrimary)),
          ),
          Text('${percent.toStringAsFixed(0)}%',
              style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: _C.primary)),
        ],
      ),
    );
  }

  Widget _reportsGrid() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Quick Reports',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: _C.textPrimary)),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              const spacing = 10.0;
              const columns = 3;
              final totalSpacing = spacing * (columns - 1);
              final tileWidth = (constraints.maxWidth - totalSpacing) / columns;
              return Wrap(
                spacing: spacing,
                runSpacing: 14,
                children: [
                  SizedBox(
                    width: tileWidth,
                    child: _reportTile(
                        'Fee Collection', Icons.account_balance_wallet_rounded,
                        () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => FeeCollectionReportPage(
                                collegeId: _college)))),
                  ),
                  SizedBox(
                    width: tileWidth,
                    child: _reportTile('Pending Fees', Icons.schedule_rounded,
                        () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => PendingFeesReportPage(
                                collegeId: _college)))),
                  ),
                  SizedBox(
                    width: tileWidth,
                    child: _reportTile('Student Wise', Icons.people_rounded,
                        () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => StudentWiseFeeReportPage(
                                collegeId: _college)))),
                  ),
                  SizedBox(
                    width: tileWidth,
                    child: _reportTile(
                        'Student Statement', Icons.receipt_long_rounded,
                        () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => IndividualStudentFeeStatementPage(
                                collegeId: _college)))),
                  ),
                  SizedBox(
                    width: tileWidth,
                    child: _reportTile('Date Wise', Icons.date_range_rounded,
                        () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => DateWiseTransactionReportPage(
                                collegeId: _college)))),
                  ),
                  SizedBox(
                    width: tileWidth,
                    child: _reportTile('Concession/Scholarship',
                        Icons.local_offer_rounded,
                        () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => ConcessionScholarshipReportPage(
                                collegeId: _college)))),
                  ),
                  SizedBox(
                    width: tileWidth,
                    child: _reportTile('Refunds', Icons.keyboard_return_rounded,
                        () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => RefundReportPage(
                                collegeId: _college)))),
                  ),
                  SizedBox(
                    width: tileWidth,
                    child: _reportTile('Advance Payment', Icons.payment_rounded,
                        () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => AdvancePaymentReportPage(
                                collegeId: _college)))),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _reportTile(String label, IconData icon, VoidCallback onTap) {
    return SizedBox(
      width: double.infinity,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
          decoration: BoxDecoration(
            color: _C.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _C.border),
            boxShadow: [
              BoxShadow(
                color: _C.primary.withOpacity(0.04),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: _C.primary.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon,
                    color: _C.primary, size: 20),
              ),
              const SizedBox(height: 8),
              Text(label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: _C.textPrimary)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _exportRow(FeesReport report) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
      child: Row(
        children: [
          Expanded(
            child: _exportButton('Export Collection', Icons.table_view_rounded,
                () => _exportCollectionCsv(report)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _exportButton('Export Departments', Icons.picture_as_pdf_rounded,
                () => _exportDepartmentsCsv(report)),
          ),
        ],
      ),
    );
  }

  Widget _exportButton(String label, IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: _C.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _C.primary.withOpacity(0.3)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: _C.primary, size: 19),
            const SizedBox(width: 8),
            Text(label,
                style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: _C.primary)),
          ],
        ),
      ),
    );
  }

  Future<void> _exportCollectionCsv(FeesReport report) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await shareCsv(
        filename: 'fees_collection_${report.period.replaceAll(' ', '_')}',
        headers: ['Period', 'Amount (INR)'],
        rows: [
          for (final p in report.points) [p.label, p.amount.round().toString()],
        ],
      );
      messenger.showSnackBar(
        const SnackBar(content: Text('Collection report exported')),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Export failed: $e')));
    }
  }

  Future<void> _exportDepartmentsCsv(FeesReport report) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await shareCsv(
        filename: 'fees_departments_${report.period.replaceAll(' ', '_')}',
        headers: ['Department', 'Amount (INR)', 'Share (%)'],
        rows: [
          for (final d in report.departments)
            [d.name, d.amount.round().toString(), d.percent.toStringAsFixed(1)],
        ],
      );
      messenger.showSnackBar(
        const SnackBar(content: Text('Department report exported')),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Export failed: $e')));
    }
  }
}

class _BarChartPainter extends CustomPainter {
  final List<ReportPoint> points;
  _BarChartPainter({required this.points});

  static const _grid = Color(0xFFECE7EE);

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) {
      _text(canvas, 'No collection data yet',
          Offset(size.width / 2, size.height / 2),
          const TextStyle(
              color: _C.textMuted,
              fontSize: 13,
              fontWeight: FontWeight.w600),
          alignCenter: true);
      return;
    }
    const left = 44.0, right = 8.0, top = 12.0, bottom = 30.0;
    final w = size.width - left - right;
    final h = size.height - top - bottom;
    if (w <= 0 || h <= 0) return;

    final maxV = points.fold<double>(0, (m, p) => p.amount > m ? p.amount : m);
    final peak = (maxV <= 0 ? 1 : maxV) * 1.15;
    final n = points.length;

    final gridPaint = Paint()
      ..color = _grid
      ..strokeWidth = 1;
    const labelStyle =
        TextStyle(color: _C.textMuted, fontSize: 10, fontWeight: FontWeight.w600);
    for (var g = 0; g <= 4; g++) {
      final frac = g / 4;
      final y = top + h * frac;
      canvas.drawLine(Offset(left, y), Offset(left + w, y), gridPaint);
      _text(canvas, _axis(peak * (1 - frac)), Offset(left - 6, y - 6),
          labelStyle,
          alignRight: true);
    }

    final slot = w / n;
    final barW = (slot * 0.55).clamp(10.0, 44.0);

    for (var i = 0; i < n; i++) {
      final cx = left + slot * i + slot / 2;
      final barH = (points[i].amount / peak) * h;
      final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(cx - barW / 2, top + h - barH, barW, barH),
          Radius.circular(barW / 2));
      final paint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_C.primary, _C.primaryDark.withOpacity(0.85)],
        ).createShader(Rect.fromLTWH(
            cx - barW / 2, top + h - barH, barW, barH));
      canvas.drawRRect(rect, paint);

      _text(canvas, points[i].label, Offset(cx, top + h + 8), labelStyle,
          alignCenter: true);
    }
  }

  String _axis(double v) {
    if (v >= 100000) {
      final lakhs = v / 100000;
      final text = lakhs == lakhs.roundToDouble()
          ? lakhs.toStringAsFixed(0)
          : lakhs.toStringAsFixed(1);
      return '₹${text}L';
    }
    return '₹${v.round()}';
  }

  void _text(Canvas canvas, String value, Offset at, TextStyle style,
      {bool alignRight = false, bool alignCenter = false}) {
    final tp = TextPainter(
      text: TextSpan(text: value, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    var dx = at.dx;
    if (alignCenter) {
      dx -= tp.width / 2;
    } else if (alignRight) {
      dx -= tp.width;
    }
    tp.paint(canvas, Offset(dx, at.dy));
  }

  @override
  bool shouldRepaint(covariant _BarChartPainter oldDelegate) =>
      oldDelegate.points.length != points.length;
}

class _DonutPainter extends CustomPainter {
  final List<DeptShare> data;
  _DonutPainter(this.data);

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = 22.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - stroke / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final total = data.fold<double>(0, (s, d) => s + d.percent);
    final denom = total <= 0 ? 1 : total;

    var start = -math.pi / 2;
    for (final d in data) {
      final sweep = (d.percent / denom) * math.pi * 2;
      final paint = Paint()
        ..color = _hexColor(d.color, _C.primary)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(rect, start, sweep, false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      oldDelegate.data.length != data.length;
}