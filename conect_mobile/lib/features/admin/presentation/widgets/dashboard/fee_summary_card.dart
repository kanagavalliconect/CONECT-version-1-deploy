import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../../core/theme/theme_tokens.dart';
import '../../data/models/dashboard_v3_models.dart';

class FeeSummaryCard extends ConsumerWidget {
  final FeeSummary fees;
  const FeeSummaryCard({super.key, required this.fees});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final cardBorder = Color.lerp(t.border, t.surface, 0.45) ?? t.border;
    final inr = NumberFormat.decimalPattern('en_IN');
    final pct = fees.collectionPercent;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => context.push('/admin/fees/analytics'),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('₹${inr.format(fees.collected)} collected',
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: t.primary)),
                    Text('of ₹${inr.format(fees.expected)} expected',
                        style: TextStyle(fontSize: 12, color: t.textMuted)),
                  ],
                ),
              ),
              Text('$pct%',
                  style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      color: pct >= 75
                          ? t.success
                          : pct >= 50
                              ? t.warning
                              : t.danger)),
            ]),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: (pct / 100).clamp(0, 1).toDouble(),
                minHeight: 12,
                backgroundColor: t.surfaceAlt,
                valueColor: AlwaysStoppedAnimation(pct >= 75
                    ? t.success
                    : pct >= 50
                        ? t.warning
                        : t.danger),
              ),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: _Chip(
                  label: 'Pending',
                  amount: fees.pending,
                  count: fees.pendingCount,
                  color: t.warning,
                  t: t,
                  onTap: () => context.push('/admin/fees/list?status=PENDING'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _Chip(
                  label: 'Overdue',
                  amount: fees.overdue,
                  count: fees.overdueCount,
                  color: t.danger,
                  t: t,
                  onTap: () => context.push('/admin/fees/list?status=OVERDUE'),
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final int amount, count;
  final Color color;
  final ThemeTokens t;
  final VoidCallback onTap;
  const _Chip({
    required this.label,
    required this.amount,
    required this.count,
    required this.color,
    required this.t,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final inr = NumberFormat.decimalPattern('en_IN');
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('₹${inr.format(amount)}',
                style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w800, color: color)),
            Text('$label ($count)',
                style: TextStyle(
                    fontSize: 10,
                    color: t.textMuted,
                    fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
