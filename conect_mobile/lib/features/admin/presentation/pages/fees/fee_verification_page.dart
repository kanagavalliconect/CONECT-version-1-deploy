import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/admin_fees_provider.dart';
import '../../../data/models/fee_models.dart';

class FeeVerificationPage extends ConsumerWidget {
  const FeeVerificationPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final payments = ref.watch(pendingFeePaymentsProvider);
    return Scaffold(
      backgroundColor: t.background,
      body: RefreshIndicator(
        color: t.primary,
        onRefresh: () async {
          ref.invalidate(pendingFeePaymentsProvider);
          await ref.read(pendingFeePaymentsProvider.future);
        },
        child: payments.when(
          loading: () =>
              Center(child: CircularProgressIndicator(color: t.primary)),
          error: (error, _) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              const SizedBox(height: 120),
              Icon(Icons.cloud_off_outlined, size: 48, color: t.danger),
              const SizedBox(height: 12),
              Center(
                  child: Text('Unable to load pending payments',
                      style: TextStyle(
                          color: t.textPrimary, fontWeight: FontWeight.w700))),
              const SizedBox(height: 8),
              Center(
                  child: TextButton.icon(
                      onPressed: () =>
                          ref.invalidate(pendingFeePaymentsProvider),
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Try again'))),
            ],
          ),
          data: (items) {
            if (items.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(24),
                children: [
                  const SizedBox(height: 100),
                  Icon(Icons.verified_outlined, size: 56, color: t.success),
                  const SizedBox(height: 14),
                  Center(
                      child: Text('All payments are up to date',
                          style: TextStyle(
                              color: t.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w800))),
                  const SizedBox(height: 6),
                  Center(
                      child: Text(
                          'Pending bank, cheque, and UPI submissions will appear here.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: t.textMuted))),
                ],
              );
            }
            return ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: items.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                        '${items.length} payment(s) awaiting verification',
                        style: TextStyle(
                            color: t.textMuted, fontWeight: FontWeight.w600)),
                  );
                }
                final item = items[index - 1];
                return _PendingPaymentCard(
                  item: item,
                  t: t,
                  onVerify: () => _verify(context, ref, item),
                  onReject: () => _reject(context, ref, item),
                  onOpenFee: () => context.push('/admin/fees/${item.feeId}'),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Future<void> _verify(BuildContext context, WidgetRef ref,
      PendingFeePaymentModel payment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Verify payment?'),
        content: Text(
            'Confirm ${_currency(payment.amount)} received from ${payment.studentName} via ${payment.paymentMode.replaceAll('_', ' ')}. The fee balance will update and a receipt will be created.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Verify payment')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(adminFeesRepositoryProvider).verifyPayment(payment.id);
      _invalidateFeeViews(ref, payment.feeId);
      if (context.mounted)
        _message(context, 'Payment verified and receipt created.');
    } catch (error) {
      if (context.mounted)
        _message(context, 'Could not verify payment: $error');
    }
  }

  Future<void> _reject(BuildContext context, WidgetRef ref,
      PendingFeePaymentModel payment) async {
    final reasonController = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reject payment submission'),
        content: TextField(
          controller: reasonController,
          autofocus: true,
          minLines: 2,
          maxLines: 4,
          decoration: const InputDecoration(
              labelText: 'Reason for rejection', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel')),
          FilledButton.tonal(
            onPressed: () {
              final value = reasonController.text.trim();
              if (value.isNotEmpty) Navigator.pop(dialogContext, value);
            },
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    reasonController.dispose();
    if (reason == null) return;
    try {
      await ref
          .read(adminFeesRepositoryProvider)
          .rejectPayment(payment.id, reason);
      _invalidateFeeViews(ref, payment.feeId);
      if (context.mounted)
        _message(context, 'Payment rejected. Fee balance is unchanged.');
    } catch (error) {
      if (context.mounted)
        _message(context, 'Could not reject payment: $error');
    }
  }

  void _invalidateFeeViews(WidgetRef ref, String feeId) {
    ref.invalidate(pendingFeePaymentsProvider);
    ref.invalidate(feeDetailProvider(feeId));
    ref.invalidate(feesListProvider);
    ref.invalidate(feesDashboardProvider);
  }

  void _message(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  static String _currency(int amount) =>
      '₹${NumberFormat.decimalPattern('en_IN').format(amount)}';
}

class _PendingPaymentCard extends StatelessWidget {
  final PendingFeePaymentModel item;
  final ThemeTokens t;
  final VoidCallback onVerify;
  final VoidCallback onReject;
  final VoidCallback onOpenFee;

  const _PendingPaymentCard({
    required this.item,
    required this.t,
    required this.onVerify,
    required this.onReject,
    required this.onOpenFee,
  });

  @override
  Widget build(BuildContext context) {
    final instrument = item.paymentMode == 'CHEQUE'
        ? 'Cheque ${item.instrumentNumber ?? ''}'
        : item.transactionReference ?? 'Reference not supplied';
    return Card(
      color: t.surface,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: t.border)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                    backgroundColor: t.warning.withOpacity(0.12),
                    child: Icon(Icons.hourglass_top_rounded, color: t.warning)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.studentName,
                          style: TextStyle(
                              color: t.textPrimary,
                              fontWeight: FontWeight.w800)),
                      Text(item.feeTitle,
                          style: TextStyle(color: t.textMuted, fontSize: 12)),
                    ],
                  ),
                ),
                Text(_PendingPaymentCard._currency(item.amount),
                    style: TextStyle(
                        color: t.textPrimary,
                        fontWeight: FontWeight.w900,
                        fontSize: 16)),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _detailChip(t, Icons.payments_outlined,
                    item.paymentMode.replaceAll('_', ' ')),
                _detailChip(t, Icons.tag_rounded, instrument),
                if (item.bankName?.isNotEmpty == true)
                  _detailChip(
                      t, Icons.account_balance_outlined, item.bankName!),
                if (item.classLabel.isNotEmpty)
                  _detailChip(t, Icons.class_outlined, item.classLabel),
              ],
            ),
            if (item.admissionNo.isNotEmpty ||
                item.remarks?.isNotEmpty == true) ...[
              const SizedBox(height: 8),
              Text(
                  [
                    if (item.admissionNo.isNotEmpty)
                      'Admission: ${item.admissionNo}',
                    if (item.remarks?.isNotEmpty == true) item.remarks!,
                  ].join(' · '),
                  style: TextStyle(color: t.textMuted, fontSize: 12)),
            ],
            const SizedBox(height: 4),
            Text(
                'Submitted ${DateFormat.yMMMd().add_jm().format(item.createdAt)}',
                style: TextStyle(color: t.textMuted, fontSize: 11)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                    onPressed: onVerify,
                    icon: const Icon(Icons.verified_rounded),
                    label: const Text('Verify')),
                OutlinedButton.icon(
                    onPressed: onReject,
                    icon: const Icon(Icons.close_rounded),
                    label: const Text('Reject')),
                TextButton.icon(
                    onPressed: onOpenFee,
                    icon: const Icon(Icons.receipt_long_outlined),
                    label: const Text('Fee details')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailChip(ThemeTokens tokens, IconData icon, String label) => Chip(
        avatar: Icon(icon, size: 16, color: tokens.primary),
        label: Text(label,
            style: TextStyle(color: tokens.textPrimary, fontSize: 11)),
        backgroundColor: tokens.surface,
        side: BorderSide(color: tokens.border),
        visualDensity: VisualDensity.compact,
      );

  static String _currency(int amount) =>
      '₹${NumberFormat.decimalPattern('en_IN').format(amount)}';
}
