import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/admin_fees_provider.dart';

class FeesHomePage extends ConsumerWidget {
  const FeesHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(feesDashboardProvider);

    return Scaffold(
      backgroundColor: t.background,
      body: RefreshIndicator(
        color: t.primary,
        onRefresh: () async => ref.invalidate(feesDashboardProvider),
        child: async.when(
          loading: () =>
              Center(child: CircularProgressIndicator(color: t.primary)),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error_outline, size: 48, color: t.danger),
                  const SizedBox(height: 12),
                  Text('Failed to load fees',
                      style: TextStyle(
                          fontWeight: FontWeight.w800, color: t.textPrimary)),
                  const SizedBox(height: 6),
                  Text('$e',
                      style: TextStyle(fontSize: 12, color: t.textMuted)),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => ref.invalidate(feesDashboardProvider),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
          data: (d) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _statGrid(t, d),
                const SizedBox(height: 20),
                _collectionSummary(t, context, d),
                const SizedBox(height: 20),
                _actionsRow(t, context),
                const SizedBox(height: 12),
                _transactionReportAction(t, context),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Text('Recent Transactions',
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: t.textPrimary)),
                    ),
                    TextButton.icon(
                      onPressed: () => context.push('/admin/fees/list'),
                      icon:
                          Icon(Icons.chevron_right, size: 16, color: t.primary),
                      label: Text('View all',
                          style: TextStyle(color: t.primary, fontSize: 12)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (d.recent.isEmpty)
                  _emptyCard(t, 'No transactions yet')
                else
                  ...d.recent.map((r) => _recentTile(t, context, r)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _collectionSummary(ThemeTokens t, BuildContext context, d) {
    final metrics = [
      ('Total fee demand', d.totalDemand, Icons.request_quote_outlined),
      ("Today's collection", d.todayCollection, Icons.today_outlined),
      ('This month', d.monthlyCollection, Icons.calendar_month_outlined),
      ('Online / UPI', d.onlineCollection, Icons.phone_android_rounded),
      ('Cash', d.cashCollection, Icons.payments_outlined),
      (
        'Bank transfer',
        d.bankTransferCollection,
        Icons.account_balance_outlined
      ),
      ('Cheque', d.chequeCollection, Icons.description_outlined),
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Collection snapshot',
                    style: TextStyle(
                        color: t.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w800)),
              ),
              if (d.pendingVerificationCount > 0)
                TextButton.icon(
                  onPressed: () => context.push('/admin/fees/verification'),
                  icon: Icon(Icons.fact_check_outlined,
                      color: t.primary, size: 17),
                  label: Text('Verify ${d.pendingVerificationCount}',
                      style: TextStyle(color: t.primary, fontSize: 11)),
                ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 620 ? 4 : 2;
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: metrics.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  mainAxisExtent: 68,
                ),
                itemBuilder: (context, index) {
                  final metric = metrics[index];
                  return Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: t.background,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: t.border),
                    ),
                    child: Row(
                      children: [
                        Icon(metric.$3, color: t.primary, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(metric.$1,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: t.textMuted, fontSize: 10)),
                              const SizedBox(height: 3),
                              Text('₹${_inr(metric.$2)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: t.textPrimary,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _statGrid(ThemeTokens t, d) {
    final stats = [
      (
        'Collected',
        '₹${_inr(d.collectedAmount)}',
        '${d.collectedCount} payments',
        Icons.payments,
        t.success
      ),
      (
        'Pending',
        '₹${_inr(d.pendingAmount)}',
        '${d.pendingCount} pending',
        Icons.hourglass_bottom,
        t.warning
      ),
      (
        'Overdue',
        '₹${_inr(d.overdueAmount)}',
        '${d.overdueCount} overdue',
        Icons.error_outline,
        t.danger
      ),
      (
        'Outstanding',
        '₹${_inr(d.totalOutstanding)}',
        'Pending + Overdue',
        Icons.account_balance_wallet,
        t.primary
      ),
    ];
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth > 700 ? 4 : 2;
      return GridView.count(
        crossAxisCount: cols,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: cols == 4 ? 1.45 : 1.35,
        children: stats.map((s) {
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: t.border, width: 1.2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(s.$4, color: s.$5, size: 22),
                const Spacer(),
                Text(s.$2,
                    style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                        color: s.$5)),
                const SizedBox(height: 2),
                Text(s.$1,
                    style: TextStyle(
                        fontSize: 11.5,
                        color: t.textMuted,
                        fontWeight: FontWeight.w700)),
                Text(s.$3, style: TextStyle(fontSize: 10, color: t.textMuted)),
              ],
            ),
          );
        }).toList(),
      );
    });
  }

  Widget _actionsRow(ThemeTokens t, BuildContext context) {
    final actions = [
      ('Assign Fees', Icons.add_card_rounded, '/admin/fees/assign'),
      ('All Fees', Icons.list_alt_rounded, '/admin/fees/list'),
      ('Analytics', Icons.analytics_outlined, '/admin/fees/analytics'),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 600;

        return Row(
          children: actions.map((a) {
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => context.push(a.$3),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: isWide ? 14 : 8,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: t.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: t.border,
                          width: 1.2,
                        ),
                      ),
                      child: Column(
                        children: [
                          Icon(
                            a.$2,
                            color: t.primary,
                            size: 23,
                          ),
                          const SizedBox(height: 7),
                          Text(
                            a.$1,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: isWide ? 12.5 : 10.5,
                              color: t.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _transactionReportAction(ThemeTokens t, BuildContext context) {
    return Material(
      color: t.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.push('/admin/fees/transactions'),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: t.border),
          ),
          child: Row(
            children: [
              Icon(Icons.date_range_rounded, color: t.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Date-wise Transaction Report',
                        style: TextStyle(
                            color: t.textPrimary,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text('Transactions between selected dates',
                        style: TextStyle(color: t.textMuted, fontSize: 11)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: t.textMuted),
            ],
          ),
        ),
      ),
    );
  }

  Widget _recentTile(ThemeTokens t, BuildContext context, r) {
    final color = r.status == 'PAID'
        ? t.success
        : r.status == 'OVERDUE'
            ? t.danger
            : t.warning;
    return InkWell(
      onTap: () => context.push('/admin/fees/${r.id}'),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: t.border, width: 1.2),
        ),
        child: Row(
          children: [
            Container(
              width: 6,
              height: 36,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          color: t.textPrimary)),
                  Text(
                    '${r.studentName} · Due ${DateFormat.yMMMd().format(r.dueDate)}',
                    style: TextStyle(fontSize: 11, color: t.textMuted),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('₹${_inr(r.amount)}',
                    style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                        color: color)),
                Text(r.status,
                    style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: color)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyCard(ThemeTokens t, String text) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: t.border, width: 1.2),
        ),
        child: Center(child: Text(text, style: TextStyle(color: t.textMuted))),
      );

  String _inr(int v) => NumberFormat.decimalPattern('en_IN').format(v);
}
