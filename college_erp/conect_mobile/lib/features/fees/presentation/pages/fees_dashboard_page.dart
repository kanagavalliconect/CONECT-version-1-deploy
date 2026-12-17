import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../../core/navigation/auto_refresh.dart';
import '../../data/fees_models.dart';
import '../../data/fees_repository.dart';
import '../fees_providers.dart';
import 'add_fees_page.dart';
import 'collect_fees_page.dart';
import 'due_pending_page.dart';
import 'fee_receipts_page.dart';
import 'bulk_assign_fees_page.dart';
import 'fee_defaulters_page.dart';
import 'fee_installments_page.dart';
import 'fees_reports_page.dart';
import 'fees_settings_page.dart';

// ═══════════════════════════════════════════════════════════════════════════
//  FEES & FINANCE DASHBOARD — real data via FeesRepository.
//  Theme, hand-drawn charts, cards and the page live in this one file.
// ═══════════════════════════════════════════════════════════════════════════

// ─── THEME ────────────────────────────────────────────────────────────────
class FeesColors {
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

  static const LinearGradient primaryGradient = LinearGradient(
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

// ─── FORMATTERS ───────────────────────────────────────────────────────────
String formatRupees(double amount) {
  if (amount >= 100000) {
    final lakhs = amount / 100000;
    return '₹${lakhs.toStringAsFixed(2)} L';
  }
  final rounded = amount.round();
  final buf = StringBuffer();
  final digits = rounded.toString();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
    buf.write(digits[i]);
  }
  return '₹$buf';
}

String formatAxis(double amount) {
  if (amount >= 100000) {
    final lakhs = amount / 100000;
    final text = lakhs == lakhs.roundToDouble()
        ? lakhs.toStringAsFixed(0)
        : lakhs.toStringAsFixed(1);
    return '₹${text}L';
  }
  return '₹${amount.round()}';
}

String _formatTxTime(String iso) {
  final dt = DateTime.tryParse(iso);
  if (dt == null) return '';
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];
  final now = DateTime.now();
  final dateStr =
      '${months[dt.month - 1]} ${dt.day}, ${dt.year}';
  String two(int n) => n.toString().padLeft(2, '0');
  final timeStr =
      '${two(dt.hour)}:${two(dt.minute)}';
  if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
    return 'Today, $timeStr';
  }
  return '$dateStr · $timeStr';
}

// ─── WIDGET: COLLEGE HEADER ───────────────────────────────────────────────
class CollegeHeader extends StatelessWidget {
  final String collegeName;
  final String tagline;
  final int notificationCount;
  final VoidCallback onBellTap;

  const CollegeHeader({
    super.key,
    required this.collegeName,
    this.tagline = 'Learn • Innovate • Excel',
    this.notificationCount = 0,
    required this.onBellTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: FeesColors.primaryGradient,
        boxShadow: [
          BoxShadow(
            color: FeesColors.primary.withOpacity(0.28),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -12,
            bottom: -22,
            child: Icon(Icons.account_balance_rounded,
                size: 150, color: Colors.white.withOpacity(0.06)),
          ),
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.16),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withOpacity(0.25)),
                ),
                child: const Icon(Icons.account_balance_rounded,
                    color: Colors.white, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(collegeName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.2)),
                    const SizedBox(height: 4),
                    Text(tagline,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: Colors.white.withOpacity(0.85),
                            fontSize: 12,
                            fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              _bell(),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bell() {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onBellTap,
            borderRadius: BorderRadius.circular(30),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.16),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.notifications_rounded,
                  color: Colors.white, size: 22),
            ),
          ),
        ),
        if (notificationCount > 0)
          Positioned(
            top: -2,
            right: -2,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFFE53935),
                shape: BoxShape.circle,
                border: Border.all(color: FeesColors.primaryDark, width: 1.5),
              ),
              child: Text(notificationCount.toString(),
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w900)),
            ),
          ),
      ],
    );
  }
}

// ─── WIDGET: SUMMARY CARD + GRID ──────────────────────────────────────────
class SummaryCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final List<Color> gradient;
  final String? footnote;

  const SummaryCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.gradient,
    this.footnote,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          colors: gradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: gradient.last.withOpacity(0.30),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.22),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: Colors.white, size: 20),
          ),
          const SizedBox(height: 14),
          Text(value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.4)),
          const SizedBox(height: 4),
          Text(title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: Colors.white.withOpacity(0.92),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600)),
          if (footnote != null) ...[
            const SizedBox(height: 6),
            Text(footnote!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: Colors.white.withOpacity(0.75),
                    fontSize: 11,
                    fontWeight: FontWeight.w500)),
          ],
        ],
      ),
    );
  }
}

class SummaryGrid extends StatelessWidget {
  final FeesSummary summary;
  const SummaryGrid({super.key, required this.summary});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        IntrinsicHeight(
          child: Row(
            children: [
              Expanded(
                child: SummaryCard(
                  title: 'Total Fees Collected',
                  value: formatRupees(summary.collected),
                  icon: Icons.account_balance_wallet_rounded,
                  gradient: const [Color(0xFF16834A), Color(0xFF22A559)],
                  footnote: '${summary.fullyPaidPercent}% students fully paid',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SummaryCard(
                  title: 'Pending Fees',
                  value: formatRupees(summary.pending),
                  icon: Icons.schedule_rounded,
                  gradient: const [Color(0xFFF59E0B), Color(0xFFFBBF24)],
                  footnote: 'outstanding',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            children: [
              Expanded(
                child: SummaryCard(
                  title: 'Total Students',
                  value: summary.totalStudents.toString(),
                  icon: Icons.groups_rounded,
                  gradient: const [Color(0xFF7C3AED), Color(0xFFA78BFA)],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SummaryCard(
                  title: 'Fully Paid Students',
                  value: summary.fullyPaid.toString(),
                  icon: Icons.check_circle_rounded,
                  gradient: const [Color(0xFF16834A), Color(0xFF4ADE80)],
                  footnote: '${summary.fullyPaidPercent}% of total',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─── WIDGET: COLLECTION CHART ─────────────────────────────────────────────
class CollectionChartCard extends StatelessWidget {
  final List<CollectionPoint> points;
  const CollectionChartCard({super.key, required this.points});

  @override
  Widget build(BuildContext context) {
    final latest = points.isEmpty ? 0.0 : points.last.amount;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: FeesColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: FeesColors.border),
        boxShadow: [
          BoxShadow(
            color: FeesColors.primary.withOpacity(0.05),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Fee Collection Overview',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: FeesColors.textPrimary)),
          const SizedBox(height: 12),
          Row(
            children: [
              const Text('Latest month',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: FeesColors.textMuted)),
              const Spacer(),
              Text(formatRupees(latest),
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: FeesColors.primary)),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 210,
            child: CustomPaint(
              size: Size.infinite,
              painter: _LineChartPainter(points: points),
            ),
          ),
        ],
      ),
    );
  }
}

class _LineChartPainter extends CustomPainter {
  final List<CollectionPoint> points;
  _LineChartPainter({required this.points});

  static const _grid = Color(0xFFECE7EE);

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) {
      _text(canvas, 'No collection data yet', Offset(size.width / 2, size.height / 2),
          const TextStyle(color: FeesColors.textMuted, fontSize: 13, fontWeight: FontWeight.w600),
          alignCenter: true);
      return;
    }
    const left = 46.0, right = 14.0, top = 14.0, bottom = 26.0;
    final w = size.width - left - right;
    final h = size.height - top - bottom;
    if (w <= 0 || h <= 0) return;

    final maxAmount =
        points.fold<double>(0, (m, e) => e.amount > m ? e.amount : m);
    final maxV = (maxAmount <= 0 ? 1 : maxAmount) * 1.18;
    final n = points.length;
    final stepX = n > 1 ? w / (n - 1) : 0.0;

    Offset pos(int i, double v) =>
        Offset(left + i * stepX, top + h - (v / maxV) * h);

    final gridPaint = Paint()
      ..color = _grid
      ..strokeWidth = 1;
    const labelStyle = TextStyle(
        color: FeesColors.textMuted,
        fontSize: 10,
        fontWeight: FontWeight.w600);
    for (var g = 0; g <= 4; g++) {
      final frac = g / 4;
      final y = top + h * frac;
      canvas.drawLine(Offset(left, y), Offset(left + w, y), gridPaint);
      _text(canvas, formatAxis(maxV * (1 - frac)), Offset(left - 8, y - 6),
          labelStyle,
          alignRight: true);
    }

    final areaPath = Path()..moveTo(left, top + h);
    for (var i = 0; i < n; i++) {
      final p = pos(i, points[i].amount);
      areaPath.lineTo(p.dx, p.dy);
    }
    areaPath.lineTo(left + (n - 1) * stepX, top + h);
    areaPath.close();
    final areaPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          FeesColors.primary.withOpacity(0.28),
          FeesColors.primary.withOpacity(0.0),
        ],
      ).createShader(Rect.fromLTWH(left, top, w, h));
    canvas.drawPath(areaPath, areaPaint);

    final linePath = Path();
    final first = pos(0, points[0].amount);
    linePath.moveTo(first.dx, first.dy);
    for (var i = 1; i < n; i++) {
      final p = pos(i, points[i].amount);
      linePath.lineTo(p.dx, p.dy);
    }
    final linePaint = Paint()
      ..color = FeesColors.primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(linePath, linePaint);

    for (var i = 0; i < n; i++) {
      final p = pos(i, points[i].amount);
      canvas.drawCircle(p, 5, Paint()..color = Colors.white);
      canvas.drawCircle(
          p,
          5,
          Paint()
            ..color = FeesColors.primary
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5);
      _text(canvas, points[i].label, Offset(p.dx, top + h + 8), labelStyle,
          alignCenter: true);
    }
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
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// ─── WIDGET: DEPARTMENT DONUT ─────────────────────────────────────────────
class DepartmentDonutCard extends StatelessWidget {
  final List<DeptShare> data;
  const DepartmentDonutCard({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: FeesColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: FeesColors.border),
        boxShadow: [
          BoxShadow(
            color: FeesColors.primary.withOpacity(0.05),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Department-wise Collection',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: FeesColors.textPrimary)),
          const SizedBox(height: 16),
          if (data.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text('No fee data yet',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: FeesColors.textMuted)),
              ),
            )
          else
            Row(
              children: [
                SizedBox(
                  width: 140,
                  height: 140,
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: _DonutPainter(data),
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    children: [
                      for (final d in data) _legendRow(d),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _legendRow(DeptShare d) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: _hexColor(d.color, FeesColors.primary),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(d.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: FeesColors.textPrimary)),
          ),
          Text('${d.percent.toStringAsFixed(0)}%',
              style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: FeesColors.primary)),
        ],
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<DeptShare> data;
  _DonutPainter(this.data);

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = 24.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - stroke / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final total = data.fold<double>(0, (s, d) => s + d.percent);
    final denom = total <= 0 ? 1 : total;

    var start = -math.pi / 2;
    for (final d in data) {
      final sweep = (d.percent / denom) * math.pi * 2;
      final paint = Paint()
        ..color = _hexColor(d.color, FeesColors.primary)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(rect, start, sweep, false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

// ─── WIDGET: TRANSACTIONS ─────────────────────────────────────────────────
class TransactionsCard extends StatelessWidget {
  final List<FeesTransaction> txns;
  final VoidCallback onViewAll;
  const TransactionsCard(
      {super.key, required this.txns, required this.onViewAll});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: FeesColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: FeesColors.border),
        boxShadow: [
          BoxShadow(
            color: FeesColors.primary.withOpacity(0.05),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('Recent Transactions',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: FeesColors.textPrimary)),
              const Spacer(),
              InkWell(
                onTap: onViewAll,
                borderRadius: BorderRadius.circular(8),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Text('View All',
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: FeesColors.primary)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (txns.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text('No transactions yet',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: FeesColors.textMuted)),
              ),
            )
          else
            for (final t in txns) _txnRow(t),
        ],
      ),
    );
  }

  Widget _txnRow(FeesTransaction t) {
    final isRefund = t.isRefund;
    final icon = _iconFor(t.type);
    final statusColor = isRefund ? FeesColors.warning : FeesColors.success;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: (isRefund ? FeesColors.warning : FeesColors.primary)
                  .withOpacity(0.10),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon,
                color: isRefund ? FeesColors.warning : FeesColors.primary,
                size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${t.name} · ${t.studentId}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: FeesColors.textPrimary)),
                const SizedBox(height: 3),
                Text(t.mode,
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: FeesColors.textMuted)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                  isRefund
                      ? '-${formatRupees(t.amount)}'
                      : formatRupees(t.amount),
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: isRefund
                          ? FeesColors.warning
                          : FeesColors.textPrimary)),
              const SizedBox(height: 4),
              Text(t.displayStatus,
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: statusColor)),
              const SizedBox(height: 2),
              Text(_formatTxTime(t.time),
                  style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                      color: FeesColors.textMuted)),
            ],
          ),
        ],
      ),
    );
  }

  IconData _iconFor(String type) {
    switch (type) {
      case 'bank':
        return Icons.account_balance_rounded;
      case 'refund':
        return Icons.keyboard_return_rounded;
      default:
        return Icons.qr_code_scanner_rounded;
    }
  }
}

// ─── WIDGET: QUICK ACTIONS ────────────────────────────────────────────────
class QuickActionsSection extends StatelessWidget {
  final ValueChanged<String> onSelect;
  const QuickActionsSection({super.key, required this.onSelect});

  static const _actions = <MapEntry<String, IconData>>[
    MapEntry('Add Fees', Icons.add_circle_rounded),
    MapEntry('Collect Fees', Icons.add_card_rounded),
    MapEntry('Fee Receipts', Icons.receipt_long_rounded),
    MapEntry('Due & Pending', Icons.pending_actions_rounded),
    MapEntry('Reports', Icons.bar_chart_rounded),
    MapEntry('Defaulters', Icons.warning_amber_rounded),
    MapEntry('Bulk Assign', Icons.group_add_rounded),
    MapEntry('Installments', Icons.payments_rounded),
    MapEntry('Late Fees', Icons.hourglass_bottom_rounded),
    MapEntry('Settings', Icons.settings_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: FeesColors.primaryGradient,
        boxShadow: [
          BoxShadow(
            color: FeesColors.primary.withOpacity(0.25),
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
              const Text('Quick Actions',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w800)),
              const Spacer(),
              Text('Manage fees & finance',
                  style: TextStyle(
                      color: Colors.white.withOpacity(0.75),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500)),
            ],
          ),
          const SizedBox(height: 16),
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
                  for (var i = 0; i < _actions.length; i++)
                    SizedBox(
                      width: tileWidth,
                      child: _actionTile(
                        _actions[i].key,
                        _actions[i].value,
                        highlighted: i == 0,
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _actionTile(String label, IconData icon, {bool highlighted = false}) {
    return InkWell(
      onTap: () => onSelect(label),
      borderRadius: BorderRadius.circular(14),
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: highlighted ? Colors.white : Colors.white.withOpacity(0.18),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(
                  color: Colors.white.withOpacity(highlighted ? 1 : 0.22)),
              boxShadow: highlighted
                  ? [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.15),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: Icon(icon,
                color: highlighted ? FeesColors.primary : Colors.white,
                size: 24),
          ),
          const SizedBox(height: 8),
          Text(label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: Colors.white.withOpacity(0.95),
                  fontSize: 10.5,
                  fontWeight: highlighted ? FontWeight.w900 : FontWeight.w700,
                  height: 1.1)),
        ],
      ),
    );
  }
}

// ─── PAGE ─────────────────────────────────────────────────────────────────
class FeesDashboardPage extends ConsumerStatefulWidget {
  final String? collegeId;
  final String collegeName;

  const FeesDashboardPage({
    super.key,
    this.collegeId,
    this.collegeName = 'SM College of Education',
  });

  @override
  ConsumerState<FeesDashboardPage> createState() => _FeesDashboardPageState();
}

class _FeesDashboardPageState extends ConsumerState<FeesDashboardPage>
    with AutoRefreshOnResume<FeesDashboardPage> {
  String get _college =>
      widget.collegeId ?? ref.read(authProvider).user?.collegeId ?? '';

  @override
  void refreshOnResume() {
    final college = _college;
    ref.invalidate(feesFiltersProvider(college));
    ref.invalidate(feesDashboardProvider(
        (collegeId: college, academicYear: ref.read(feesAcademicYearProvider))));
  }

  void _onQuickAction(String action) {
    switch (action) {
      case 'Add Fees':
        Navigator.of(context).push(
          MaterialPageRoute(
              builder: (_) => AddFeesPage(collegeId: widget.collegeId)),
        );
        break;
      case 'Collect Fees':
        Navigator.of(context).push(
          MaterialPageRoute(
              builder: (_) => CollectFeesPage(collegeId: widget.collegeId)),
        );
        break;
      case 'Fee Receipts':
        Navigator.of(context).push(
          MaterialPageRoute(
              builder: (_) => FeeReceiptsPage(collegeId: widget.collegeId)),
        );
        break;
      case 'Due & Pending':
        Navigator.of(context).push(
          MaterialPageRoute(
              builder: (_) => DuePendingPage(collegeId: widget.collegeId)),
        );
        break;
      case 'Reports':
        Navigator.of(context).push(
          MaterialPageRoute(
              builder: (_) => FeesReportsPage(collegeId: widget.collegeId)),
        );
        break;
      case 'Defaulters':
        Navigator.of(context).push(
          MaterialPageRoute(
              builder: (_) => FeeDefaultersPage(collegeId: widget.collegeId)),
        );
        break;
      case 'Bulk Assign':
        Navigator.of(context).push(
          MaterialPageRoute(
              builder: (_) => BulkAssignFeesPage(
                  collegeId: widget.collegeId,
                  academicYear: ref.read(feesAcademicYearProvider))),
        );
        break;
      case 'Installments':
        Navigator.of(context).push(
          MaterialPageRoute(
              builder: (_) => FeeInstallmentsPage(collegeId: widget.collegeId)),
        );
        break;
      case 'Late Fees':
        _applyLateFees();
        break;
      case 'Settings':
        Navigator.of(context).push(
          MaterialPageRoute(
              builder: (_) => FeesSettingsPage(collegeId: widget.collegeId)),
        );
        break;
    }
  }

  Future<void> _applyLateFees() async {
    final messenger = ScaffoldMessenger.of(context);
    final college = _college;
    messenger.showSnackBar(
      const SnackBar(content: Text('Applying late fees...')),
    );
    try {
      final res = await FeesRepository().applyLateFees(college);
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF16834A),
          content: Text(
              'Late fees applied: ${res['applied'] ?? 0}, skipped: ${res['skipped'] ?? 0}'),
        ),
      );
      ref.invalidate(feesDashboardProvider(
          (collegeId: college, academicYear: ref.read(feesAcademicYearProvider))));
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFFD64545),
          content: Text('Late fee failed: $e'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final college = _college;
    final filtersAsync = ref.watch(feesFiltersProvider(college));
    final years = filtersAsync.maybeWhen(
      data: (f) => f.academicYears,
      orElse: () => <String>[],
    );
    // Shared academic year (written here, read by all other fees pages).
    final sharedYear = ref.watch(feesAcademicYearProvider);
    // Default the shared selection to the first available year once, so every
    // other page inherits the same year without re-selecting it.
    final selectedYear =
        (sharedYear != null && years.contains(sharedYear)) ? sharedYear : null;
    if (selectedYear == null && sharedYear == null && years.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(feesAcademicYearProvider.notifier).state = years.first;
        }
      });
    }
    final effectiveYear =
        selectedYear ?? (years.isNotEmpty ? years.first : null);

    final dashboardAsync = ref.watch(
        feesDashboardProvider((collegeId: college, academicYear: effectiveYear)));

    return Scaffold(
      backgroundColor: FeesColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: AppColors.textOnPrimary,
        leading: const BackButton(color: AppColors.textOnPrimary),
        title: const Text('Fees & Finance',
            style: TextStyle(
                color: AppColors.textOnPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 18)),
        bottom: (dashboardAsync.isLoading && dashboardAsync.hasValue)
            ? const PreferredSize(
                preferredSize: Size.fromHeight(2),
                child: LinearProgressIndicator(
                  minHeight: 2,
                  backgroundColor: Colors.transparent,
                  color: AppColors.textOnPrimary,
                ),
              )
            : null,
      ),
      body: SafeArea(
        child: dashboardAsync.when(
        skipLoadingOnRefresh: true,
        loading: () => const Center(
            child: CircularProgressIndicator(color: FeesColors.primary)),
        error: (e, _) => _ErrorRetry(
          message: e.toString().replaceFirst('Exception: ', ''),
          onRetry: () => ref.invalidate(feesDashboardProvider((
                collegeId: college,
                academicYear: effectiveYear,
              ))),
        ),
        data: (data) => ListView(
          padding: EdgeInsets.fromLTRB(
            16, 8, 16, 8 + MediaQuery.of(context).padding.bottom,
          ),
          children: [
            CollegeHeader(
              collegeName: widget.collegeName,
              notificationCount: data.transactions.isNotEmpty ? 1 : 0,
              onBellTap: () => _onQuickAction('Fee Receipts'),
            ),
            const SizedBox(height: 18),
            const Text('Financial Overview & Collection Summary',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: FeesColors.textMuted)),
            const SizedBox(height: 12),
            _yearSelector(years, effectiveYear),
            const SizedBox(height: 18),
            SummaryGrid(summary: data.summary),
            const SizedBox(height: 18),
            CollectionChartCard(
                points: data.collection
                    .map((p) => CollectionPoint(p.label, p.amount))
                    .toList()),
            const SizedBox(height: 18),
            DepartmentDonutCard(data: data.departments),
            const SizedBox(height: 18),
            QuickActionsSection(onSelect: _onQuickAction),
            const SizedBox(height: 18),
            TransactionsCard(
              txns: data.transactions,
              onViewAll: () => _onQuickAction('Fee Receipts'),
            ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _yearSelector(List<String> years, String? selectedYear) {
    if (years.isEmpty) return const SizedBox.shrink();
    return Row(
      children: [
        const Icon(Icons.calendar_month_rounded,
            size: 16, color: FeesColors.primary),
        const SizedBox(width: 6),
        const Text('Academic Year',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: FeesColors.textMuted)),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: FeesColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: FeesColors.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: selectedYear,
              isDense: true,
              borderRadius: BorderRadius.circular(12),
              icon: const Icon(Icons.expand_more_rounded,
                  color: FeesColors.primary, size: 18),
              style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: FeesColors.textPrimary),
              items: [
                for (final y in years)
                  DropdownMenuItem<String>(value: y, child: Text(y)),
              ],
              onChanged: (v) {
                if (v != null) {
                  ref.read(feesAcademicYearProvider.notifier).state = v;
                }
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _ErrorRetry extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorRetry({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: FeesColors.primaryLight,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(Icons.error_outline_rounded,
                  color: FeesColors.primary, size: 30),
            ),
            const SizedBox(height: 16),
            Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: FeesColors.textPrimary)),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              style: FilledButton.styleFrom(
                  backgroundColor: FeesColors.primary),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
