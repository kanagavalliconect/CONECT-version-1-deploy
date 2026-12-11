import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/theme/app_colors.dart';
import '../providers/fees_provider.dart';

class FeesPage extends ConsumerStatefulWidget {
  const FeesPage({super.key});
  @override
  ConsumerState<FeesPage> createState() => _FeesPageState();
}

class _FeesPageState extends ConsumerState<FeesPage> {
  String _activeFilter = 'ALL';

  static const _filters = ['ALL', 'PENDING', 'PAID', 'OVERDUE'];

  Future<void> _payFee(FeeItem fee) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: const Text('Confirm Payment'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              fee.title,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              'Pay ₹${NumberFormat('#,##0').format(fee.amount)}?',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'This will mark the fee as paid. (Razorpay integration can be added later.)',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
            ),
            child: const Text('Pay Now'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    HapticFeedback.mediumImpact();
    final success =
        await ref.read(feesProvider.notifier).payFee(fee.id);

    if (mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              success ? '✅ Payment successful!' : 'Failed to pay',
            ),
            backgroundColor:
                success ? AppColors.success : AppColors.danger,
          ),
        );
    }
  }

  Future<void> _shareReceipt(FeeItem fee) async {
    HapticFeedback.selectionClick();
    final text = 'Fee Receipt\n\n'
        'Title: ${fee.title}\n'
        'Amount: ₹${NumberFormat('#,##0').format(fee.amount)}\n'
        'Paid on: ${fee.paidAt != null ? DateFormat('dd MMM yyyy').format(fee.paidAt!) : 'N/A'}\n'
        'Status: ${fee.status}\n\n'
        'Shared from Conect';
    await Share.share(text, subject: 'Fee Receipt - ${fee.title}');
  }

  @override
  Widget build(BuildContext context) {
    final feesAsync = ref.watch(feesProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Fees',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: () => ref.read(feesProvider.notifier).refresh(),
          ),
        ],
      ),
      body: feesAsync.when(
        loading: () => _buildSkeleton(),
        error: (e, _) => _buildErrorState(),
        data: (data) => _buildContent(data),
      ),
    );
  }

  Widget _buildContent(FeesData data) {
    final filtered = _filterFees(data.fees);

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => ref.read(feesProvider.notifier).refresh(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
        children: [
          _buildSummaryCards(data.summary),
          const SizedBox(height: 20),
          _buildFilterTabs(data.summary),
          const SizedBox(height: 16),
          if (filtered.isEmpty)
            _buildEmptyState()
          else
            ...filtered.map((fee) => _FeeCard(
                  fee: fee,
                  onPay: () => _payFee(fee),
                  onShare: () => _shareReceipt(fee),
                )),
        ],
      ),
    );
  }

  List<FeeItem> _filterFees(List<FeeItem> fees) {
    if (_activeFilter == 'ALL') return fees;
    return fees.where((f) => f.status == _activeFilter).toList();
  }

  Widget _buildSummaryCards(FeesSummary s) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _summaryCard(
                label: 'Total Due',
                amount: s.totalDue,
                color: s.totalDue > 0
                    ? AppColors.danger
                    : AppColors.success,
                icon: Icons.account_balance_wallet_rounded,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _summaryCard(
                label: 'Paid',
                amount: s.totalPaid,
                color: AppColors.success,
                icon: Icons.check_circle_rounded,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _summaryCard({
    required String label,
    required int amount,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            color.withOpacity(0.15),
            color.withOpacity(0.05),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 12),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '₹${NumberFormat('#,##0').format(amount)}',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: color,
              letterSpacing: -0.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterTabs(FeesSummary s) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _filters.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final f = _filters[i];
          final isSelected = _activeFilter == f;
          final count = _countForFilter(f, s);

          return GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _activeFilter = f);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.primary : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected
                      ? AppColors.primary
                      : AppColors.border,
                ),
              ),
              child: Row(
                children: [
                  Text(
                    _labelForFilter(f),
                    style: TextStyle(
                      color: isSelected
                          ? Colors.white
                          : AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                  if (count > 0) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? Colors.white.withOpacity(0.25)
                            : AppColors.primary.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '$count',
                        style: TextStyle(
                          color: isSelected
                              ? Colors.white
                              : AppColors.primary,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  int _countForFilter(String filter, FeesSummary s) => switch (filter) {
        'PENDING' => s.pendingCount,
        'PAID' => s.paidCount,
        'OVERDUE' => s.overdueCount,
        _ => s.totalCount,
      };

  String _labelForFilter(String f) => switch (f) {
        'ALL' => 'All',
        'PENDING' => 'Pending',
        'PAID' => 'Paid',
        'OVERDUE' => 'Overdue',
        _ => f,
      };

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.success.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_circle_outline,
              color: AppColors.success,
              size: 48,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'All caught up! 🎉',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _activeFilter == 'ALL'
                ? 'No fee records yet'
                : 'No $_activeFilter fees',
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSkeleton() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(child: _shimmerCard()),
            const SizedBox(width: 10),
            Expanded(child: _shimmerCard()),
          ],
        ),
        const SizedBox(height: 20),
        ...List.generate(
          4,
          (_) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _shimmerRow(),
          ),
        ),
      ],
    );
  }

  Widget _shimmerCard() => Container(
        height: 110,
        decoration: BoxDecoration(
          color: AppColors.surfaceAlt,
          borderRadius: BorderRadius.circular(16),
        ),
      );

  Widget _shimmerRow() => Container(
        height: 80,
        decoration: BoxDecoration(
          color: AppColors.surfaceAlt,
          borderRadius: BorderRadius.circular(14),
        ),
      );

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline,
              color: AppColors.danger,
              size: 42,
            ),
            const SizedBox(height: 12),
            const Text('Failed to load fees'),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => ref.read(feesProvider.notifier).refresh(),
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
class _FeeCard extends StatelessWidget {
  final FeeItem fee;
  final VoidCallback onPay;
  final VoidCallback onShare;

  const _FeeCard({
    required this.fee,
    required this.onPay,
    required this.onShare,
  });

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(fee.status);
    final isPast = fee.status == 'PAID';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: fee.status == 'OVERDUE'
              ? AppColors.danger.withOpacity(0.3)
              : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  fee.title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  fee.status,
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                    color: color,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '₹${NumberFormat('#,##0').format(fee.amount)}',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: color,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                isPast ? Icons.check_circle : Icons.schedule,
                size: 13,
                color: AppColors.textMuted,
              ),
              const SizedBox(width: 5),
              Text(
                isPast && fee.paidAt != null
                    ? 'Paid on ${DateFormat('dd MMM yyyy').format(fee.paidAt!)}'
                    : 'Due ${DateFormat('dd MMM yyyy').format(fee.dueDate)}'
                        '${fee.daysUntilDue < 0 ? " · ${-fee.daysUntilDue}d overdue" : fee.daysUntilDue == 0 ? " · Today" : " · ${fee.daysUntilDue}d left"}',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          if (!isPast) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: FilledButton(
                onPressed: onPay,
                style: FilledButton.styleFrom(
                  backgroundColor:
                      fee.status == 'OVERDUE'
                          ? AppColors.danger
                          : AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.payment, size: 18),
                    const SizedBox(width: 6),
                    Text(
                      'Pay ₹${NumberFormat('#,##0').format(fee.amount)}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ] else ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onShare,
                    icon: const Icon(Icons.share, size: 16),
                    label: const Text('Share Receipt'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      side: BorderSide(
                        color: AppColors.primary.withOpacity(0.3),
                      ),
                      foregroundColor: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Color _statusColor(String status) => switch (status) {
        'PAID' => AppColors.success,
        'OVERDUE' => AppColors.danger,
        'PENDING' => AppColors.warning,
        _ => AppColors.textMuted,
      };
}