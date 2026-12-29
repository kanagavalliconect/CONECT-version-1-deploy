import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
//  Premium mobile UI. Logic, providers and navigation are unchanged.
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

Color _tint(Color c, [double o = 0.1]) =>
    Color.alphaBlend(c.withOpacity(o), FeesColors.surface);

Text _t(String v, double size,
        [Color c = FeesColors.textPrimary,
        FontWeight w = FontWeight.w600,
        int lines = 1]) =>
    Text(v,
        maxLines: lines,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: size, color: c, fontWeight: w, height: 1.25));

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
  final dateStr = '${months[dt.month - 1]} ${dt.day}, ${dt.year}';
  String two(int n) => n.toString().padLeft(2, '0');
  final timeStr = '${two(dt.hour)}:${two(dt.minute)}';
  if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
    return 'Today, $timeStr';
  }
  return '$dateStr · $timeStr';
}

// ─── SHARED: CURVED HEADER EDGE + PANEL ───────────────────────────────────
class _WaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..lineTo(0, s.height - 8)
    ..quadraticBezierTo(s.width * .45, s.height + 4, s.width * .75, s.height - 3)
    ..quadraticBezierTo(s.width * .9, s.height - 7, s.width, s.height - 18)
    ..lineTo(s.width, 0)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// White card with a maroon title bar.
class _Panel extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget? trailing;
  final Widget child;
  const _Panel(
      {required this.title,
      required this.icon,
      this.trailing,
      required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: FeesColors.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: FeesColors.primary.withOpacity(.10),
              blurRadius: 12,
              offset: const Offset(0, 4)),
        ],
      ),
      child: Column(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: const BoxDecoration(gradient: FeesColors.primaryGradient),
          child: Row(children: [
            Icon(icon, size: 20, color: Colors.white),
            const SizedBox(width: 10),
            Expanded(child: _t(title, 14, Colors.white, FontWeight.w800)),
            if (trailing != null) trailing!,
          ]),
        ),
        Padding(padding: const EdgeInsets.all(14), child: child),
      ]),
    );
  }
}

// ─── WIDGET: COLLEGE HEADER ───────────────────────────────────────────────
class CollegeHeader extends StatelessWidget {
  final String collegeName;
  final String tagline;
  final int notificationCount;
  final VoidCallback onBellTap;
  final String title;
  final VoidCallback? onBack;

  const CollegeHeader({
    super.key,
    required this.collegeName,
    this.tagline = 'Learn • Innovate • Excel',
    this.notificationCount = 0,
    required this.onBellTap,
    this.title = 'Fees & Finance',
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return ClipPath(
      clipper: _WaveClipper(),
      child: Container(
        decoration: const BoxDecoration(gradient: FeesColors.primaryGradient),
        padding: EdgeInsets.fromLTRB(
            4, MediaQuery.of(context).padding.top + 8, 12, 24),
        child: Row(children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
            onPressed: onBack ?? () => Navigator.of(context).maybePop(),
          ),
          const Icon(Icons.account_balance_rounded,
              size: 32, color: Colors.white),
          const SizedBox(width: 10),
          Container(width: 1, height: 34, color: Colors.white38),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _t(title, 18, Colors.white, FontWeight.w800),
                _t(collegeName, 12, Colors.white),
              ],
            ),
          ),
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white12,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white30),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onBellTap,
              child: Center(
                child: Badge(
                  isLabelVisible: notificationCount > 0,
                  label: Text('$notificationCount'),
                  child: const Icon(Icons.notifications_none_rounded,
                      size: 22, color: Colors.white),
                ),
              ),
            ),
          ),
        ]),
      ),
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
    final accent = gradient.first;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _tint(accent, .08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withOpacity(.18)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: accent,
            child: Icon(icon, size: 20, color: Colors.white),
          ),
          const Spacer(),
          if (footnote != null)
            Flexible(
                child: _t(footnote!, 10.5, FeesColors.textMuted,
                    FontWeight.w600)),
        ]),
        const SizedBox(height: 10),
        FittedBox(
            fit: BoxFit.scaleDown,
            child: _t(value, 22, accent, FontWeight.w900)),
        _t(title, 12, FeesColors.textPrimary, FontWeight.w700),
      ]),
    );
  }
}

class SummaryGrid extends StatelessWidget {
  final FeesSummary summary;
  const SummaryGrid({super.key, required this.summary});

  @override
  Widget build(BuildContext context) {
    Widget row(SummaryCard a, SummaryCard b) => IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: a),
            const SizedBox(width: 10),
            Expanded(child: b),
          ]),
        );
    return Column(children: [
      row(
        SummaryCard(
          title: 'Fees Collected',
          value: formatRupees(summary.collected),
          icon: Icons.account_balance_wallet_rounded,
          gradient: const [Color(0xFF16834A), Color(0xFF22A559)],
          footnote: '${summary.fullyPaidPercent}% paid',
        ),
        SummaryCard(
          title: 'Pending Fees',
          value: formatRupees(summary.pending),
          icon: Icons.schedule_rounded,
          gradient: const [Color(0xFFF59E0B), Color(0xFFFBBF24)],
          footnote: 'outstanding',
        ),
      ),
      const SizedBox(height: 10),
      row(
        SummaryCard(
          title: 'Total Students',
          value: summary.totalStudents.toString(),
          icon: Icons.groups_rounded,
          gradient: const [Color(0xFF7C3AED), Color(0xFFA78BFA)],
        ),
        SummaryCard(
          title: 'Fully Paid',
          value: summary.fullyPaid.toString(),
          icon: Icons.check_circle_rounded,
          gradient: const [Color(0xFF16834A), Color(0xFF4ADE80)],
          footnote: '${summary.fullyPaidPercent}% of total',
        ),
      ),
    ]);
  }
}

// ─── WIDGET: COLLECTION CHART ─────────────────────────────────────────────
class CollectionChartCard extends StatelessWidget {
  final List<CollectionPoint> points;
  const CollectionChartCard({super.key, required this.points});

  @override
  Widget build(BuildContext context) {
    final latest = points.isEmpty ? 0.0 : points.last.amount;
    return _Panel(
      title: 'Fee Collection Overview',
      icon: Icons.show_chart_rounded,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          _t('Latest month', 12, FeesColors.textMuted),
          const Spacer(),
          _t(formatRupees(latest), 17, FeesColors.primary, FontWeight.w900),
        ]),
        const SizedBox(height: 12),
        SizedBox(
          height: 190,
          child: CustomPaint(
            size: Size.infinite,
            painter: _LineChartPainter(points: points),
          ),
        ),
      ]),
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
    return _Panel(
      title: 'Department-wise Collection',
      icon: Icons.pie_chart_rounded,
      child: data.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                  child: _t('No fee data yet', 13, FeesColors.textMuted)),
            )
          : Row(children: [
              SizedBox(
                width: 120,
                height: 120,
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _DonutPainter(data),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(children: [for (final d in data) _legendRow(d)]),
              ),
            ]),
    );
  }

  Widget _legendRow(DeptShare d) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: _hexColor(d.color, FeesColors.primary),
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(child: _t(d.name, 13)),
        _t('${d.percent.toStringAsFixed(0)}%', 13, FeesColors.primary,
            FontWeight.w800),
      ]),
    );
  }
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
    return _Panel(
      title: 'Recent Transactions',
      icon: Icons.receipt_long_rounded,
      trailing: InkWell(
        onTap: onViewAll,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
              color: Colors.white24, borderRadius: BorderRadius.circular(20)),
          child: _t('View All', 12, Colors.white, FontWeight.w800),
        ),
      ),
      child: txns.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                  child: _t('No transactions yet', 13, FeesColors.textMuted)),
            )
          : Column(children: [
              for (var i = 0; i < txns.length; i++) ...[
                if (i > 0) const Divider(height: 1, color: FeesColors.border),
                _txnRow(txns[i]),
              ],
            ]),
    );
  }

  Widget _txnRow(FeesTransaction t) {
    final isRefund = t.isRefund;
    final accent = isRefund ? FeesColors.warning : FeesColors.primary;
    final statusColor = isRefund ? FeesColors.warning : FeesColors.success;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(children: [
        CircleAvatar(
          radius: 21,
          backgroundColor: _tint(accent, .12),
          child: Icon(_iconFor(t.type), color: accent, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _t('${t.name} · ${t.studentId}', 14, FeesColors.textPrimary,
                FontWeight.w700),
            _t(t.mode, 12, FeesColors.textMuted),
            _t(_formatTxTime(t.time), 10.5, FeesColors.textMuted,
                FontWeight.w500),
          ]),
        ),
        const SizedBox(width: 8),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          _t(isRefund ? '-${formatRupees(t.amount)}' : formatRupees(t.amount),
              14, isRefund ? FeesColors.warning : FeesColors.textPrimary,
              FontWeight.w800),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
                color: _tint(statusColor, .14),
                borderRadius: BorderRadius.circular(20)),
            child: _t(t.displayStatus, 11, statusColor, FontWeight.w800),
          ),
        ]),
      ]),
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
    return _Panel(
      title: 'Quick Actions',
      icon: Icons.bolt_rounded,
      trailing: _t('Manage fees', 11.5, Colors.white70),
      child: LayoutBuilder(builder: (context, constraints) {
        const spacing = 10.0;
        const columns = 3;
        final tileWidth =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: 10,
          children: [
            for (var i = 0; i < _actions.length; i++)
              SizedBox(
                width: tileWidth,
                child: _actionTile(_actions[i].key, _actions[i].value,
                    highlighted: i == 0),
              ),
          ],
        );
      }),
    );
  }

  Widget _actionTile(String label, IconData icon, {bool highlighted = false}) {
    final bg = highlighted ? FeesColors.primary : _tint(FeesColors.primary, .07);
    final fg = highlighted ? Colors.white : FeesColors.primary;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: () => onSelect(label),
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
          child: Column(children: [
            Icon(icon, color: fg, size: 28),
            const SizedBox(height: 6),
            Text(label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: highlighted ? Colors.white : FeesColors.textPrimary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    height: 1.2)),
          ]),
        ),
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

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: Scaffold(
          backgroundColor: FeesColors.background,
          body: Column(children: [
            CollegeHeader(
              collegeName: widget.collegeName,
              notificationCount: dashboardAsync.maybeWhen(
                  data: (d) => d.transactions.isNotEmpty ? 1 : 0,
                  orElse: () => 0),
              onBellTap: () => _onQuickAction('Fee Receipts'),
            ),
            if (dashboardAsync.isLoading && dashboardAsync.hasValue)
              const LinearProgressIndicator(
                  minHeight: 2,
                  backgroundColor: Colors.transparent,
                  color: FeesColors.primary),
            Expanded(
              child: dashboardAsync.when(
                skipLoadingOnRefresh: true,
                loading: () => const Center(
                    child:
                        CircularProgressIndicator(color: FeesColors.primary)),
                error: (e, _) => _ErrorRetry(
                  message: e.toString().replaceFirst('Exception: ', ''),
                  onRetry: () => ref.invalidate(feesDashboardProvider((
                        collegeId: college,
                        academicYear: effectiveYear,
                      ))),
                ),
                data: (data) => RefreshIndicator(
                  color: FeesColors.primary,
                  onRefresh: () async {
                    refreshOnResume();
                    await ref.read(feesDashboardProvider((
                      collegeId: college,
                      academicYear: effectiveYear,
                    )).future);
                  },
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                        12, 10, 12, 20 + MediaQuery.of(context).padding.bottom),
                    children: [
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 600),
                          child: Column(children: [
                            _yearSelector(years, effectiveYear),
                            SummaryGrid(summary: data.summary),
                            const SizedBox(height: 14),
                            CollectionChartCard(
                                points: data.collection
                                    .map((p) =>
                                        CollectionPoint(p.label, p.amount))
                                    .toList()),
                            const SizedBox(height: 14),
                            DepartmentDonutCard(data: data.departments),
                            const SizedBox(height: 14),
                            QuickActionsSection(onSelect: _onQuickAction),
                            const SizedBox(height: 14),
                            TransactionsCard(
                              txns: data.transactions,
                              onViewAll: () => _onQuickAction('Fee Receipts'),
                            ),
                          ]),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _yearSelector(List<String> years, String? selectedYear) {
    if (years.isEmpty) return const SizedBox(height: 0);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(children: [
        const Icon(Icons.calendar_month_rounded,
            size: 18, color: FeesColors.primary),
        const SizedBox(width: 8),
        Expanded(
            child: _t('Financial overview & collection summary', 12,
                FeesColors.textMuted)),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: FeesColors.surface,
            borderRadius: BorderRadius.circular(20),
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
      ]),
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
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          CircleAvatar(
            radius: 32,
            backgroundColor: _tint(FeesColors.primary, .12),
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
            style: FilledButton.styleFrom(backgroundColor: FeesColors.primary),
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Retry'),
          ),
        ]),
      ),
    );
  }
}