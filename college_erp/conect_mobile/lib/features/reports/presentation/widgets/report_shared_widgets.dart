import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';

// ── Design tokens ──────────────────────────────────────────────────────────
class ReportColors {
  static const maroon = AppColors.primary;
  static const maroonLight = AppColors.surfaceAlt;
  static const groupRow = Color(0xFFE2E8F0);
  static const greyText = Color(0xFF555555);
  static const border = Color(0xFFCCCCCC);
  static const success = Color(0xFF2E7D32);
  static const danger = Color(0xFFB3261E);
  static const warning = Color(0xFFB26A00);
  static const info = Color(0xFF1F5FA8);
  static const background = Colors.white;
}

final _currencyFmt = NumberFormat.currency(locale: 'en_IN', symbol: '₹ ', decimalDigits: 0);
final _dateFmt = DateFormat('dd-MM-yyyy');

String inr(num v) => _currencyFmt.format(v);
String fmtDate(DateTime d) => _dateFmt.format(d);

// ── 1. ReportScaffold ───────────────────────────────────────────────────────
class ReportScaffold extends StatelessWidget {
  final String title;
  final List<Widget>? actions;
  final Widget body;
  const ReportScaffold({super.key, required this.title, this.actions, required this.body});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ReportColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        actions: actions,
      ),
      body: body,
    );
  }
}

// ── 2. ReportHeader ─────────────────────────────────────────────────────────
class ReportHeader extends StatelessWidget {
  final String reportTitle;
  final String subtitle;
  final String collegeName;
  const ReportHeader({super.key, required this.reportTitle, required this.subtitle, this.collegeName = 'MIT College of Agriculture and Technology'});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 12),
        Text(collegeName.toUpperCase(),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: ReportColors.maroon)),
        const SizedBox(height: 4),
        Text(reportTitle,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: ReportColors.maroon)),
        const SizedBox(height: 4),
        Text(subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: ReportColors.greyText)),
        const SizedBox(height: 8),
        Container(height: 1, color: ReportColors.maroon),
        const SizedBox(height: 12),
      ],
    );
  }
}

// ── 3. ReportFilterBar ──────────────────────────────────────────────────────
class ReportFilterBar extends StatelessWidget {
  final List<Widget> filters;
  const ReportFilterBar({super.key, required this.filters});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    if (width < 600) {
      return Wrap(spacing: 8, runSpacing: 8, children: filters);
    }
    return Wrap(spacing: 12, runSpacing: 8, children: filters);
  }
}

// ── 4. SummaryCardsRow ──────────────────────────────────────────────────────
class SummaryCardsRow extends StatelessWidget {
  final List<SummaryCardData> cards;
  const SummaryCardsRow({super.key, required this.cards});

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    int cols = width > 1024 ? cards.length.clamp(1, 5) : (width > 600 ? 2 : 2);
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: cols,
        childAspectRatio: 2.2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: cards.length,
      itemBuilder: (_, i) => _SummaryCard(data: cards[i]),
    );
  }
}

class SummaryCardData {
  final String label;
  final String value;
  final Color valueColor;
  const SummaryCardData({required this.label, required this.value, this.valueColor = ReportColors.maroon});
}

class _SummaryCard extends StatelessWidget {
  final SummaryCardData data;
  const _SummaryCard({required this.data});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ReportColors.maroonLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ReportColors.maroon, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(data.label, style: const TextStyle(fontSize: 11, color: ReportColors.greyText, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(data.value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: data.valueColor)),
        ],
      ),
    );
  }
}

// ── 5. StatusChip ───────────────────────────────────────────────────────────
class StatusChip extends StatelessWidget {
  final String label;
  final Color color;
  const StatusChip({super.key, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: color)),
    );
  }
}

// ── 6. SignatureFooter ──────────────────────────────────────────────────────
class SignatureFooter extends StatelessWidget {
  const SignatureFooter({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: const [
          _SigCol('Prepared by\n(Accounts Office)'),
          _SigCol('Verified by\n(Accountant)'),
          _SigCol('Principal'),
        ],
      ),
    );
  }
}

class _SigCol extends StatelessWidget {
  final String label;
  const _SigCol(this.label);
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(width: 120, height: 1, color: ReportColors.border),
        const SizedBox(height: 6),
        Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 10, color: ReportColors.greyText)),
      ],
    );
  }
}

// ── 7. Empty state ──────────────────────────────────────────────────────────
class ReportEmptyState extends StatelessWidget {
  const ReportEmptyState({super.key});
  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.inbox_rounded, size: 48, color: ReportColors.greyText),
          SizedBox(height: 12),
          Text('No records found', style: TextStyle(fontSize: 14, color: ReportColors.greyText)),
        ],
      ),
    );
  }
}

// ── 8. SummarySection ───────────────────────────────────────────────────────
class SummarySection extends StatelessWidget {
  final String title;
  final List<String> headers;
  final List<List<String>> rows;
  final bool totalRow;
  const SummarySection({super.key, required this.title, required this.headers, required this.rows, this.totalRow = true});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: ReportColors.maroon)),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingRowColor: WidgetStateProperty.all(ReportColors.maroon),
            headingTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
            dataRowColor: WidgetStateProperty.resolveWith((states) => ReportColors.maroonLight),
            columns: headers.map((h) => DataColumn(label: Text(h))).toList(),
            rows: rows.asMap().entries.map((e) {
              final isLast = totalRow && e.key == rows.length - 1;
              return DataRow(
                cells: e.value.map((c) => DataCell(Text(c, style: TextStyle(fontSize: 12, fontWeight: isLast ? FontWeight.bold : FontWeight.normal)))).toList(),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}
