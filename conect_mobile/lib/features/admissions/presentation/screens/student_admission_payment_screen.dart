
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/admission_payment_model.dart';
import '../providers/admission_payment_provider.dart';

class StudentAdmissionPaymentScreen extends ConsumerWidget {
  final String applicationId;

  const StudentAdmissionPaymentScreen({
    super.key,
    required this.applicationId,
  });

  String _money(double amount) => '₹${amount.toStringAsFixed(2)}';

  Future<void> _startPayment(
    BuildContext context,
    WidgetRef ref,
    double amount,
  ) async {
    try {
      final result = await ref
          .read(admissionPaymentApiProvider)
          .initiatePayment(
            applicationId: applicationId,
            amount: amount,
          );

      if (!context.mounted) return;

      final paymentId = result['paymentId']?.toString() ??
          result['id']?.toString() ??
          '';

      final orderId = result['orderId']?.toString() ?? '';
      final checkoutUrl = result['checkoutUrl']?.toString() ?? '';

      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Payment Initiated'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'The payment request was created. Complete the transaction '
                'using the configured payment gateway.',
              ),
              if (paymentId.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('Payment ID: $paymentId'),
              ],
              if (orderId.isNotEmpty)
                Text('Order ID: $orderId'),
              if (checkoutUrl.isNotEmpty) ...[
                const SizedBox(height: 8),
                const Text(
                  'A checkout URL was returned. Connect your payment '
                  'gateway checkout flow to open it.',
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
          ],
        ),
      );

      ref.invalidate(
        admissionApplicationPaymentsProvider(applicationId),
      );
      ref.invalidate(myAdmissionPaymentsProvider);
    } catch (error) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to initiate payment: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final payments = ref.watch(
      admissionApplicationPaymentsProvider(applicationId),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admission Fee Payment'),
        actions: [
          IconButton(
            onPressed: () {
              ref.invalidate(
                admissionApplicationPaymentsProvider(applicationId),
              );
            },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: payments.when(
        loading: () => const Center(
          child: CircularProgressIndicator(),
        ),
        error: (error, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Unable to load payment details'),
                const SizedBox(height: 8),
                Text(
                  error.toString(),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => ref.invalidate(
                    admissionApplicationPaymentsProvider(applicationId),
                  ),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (summary) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(
              admissionApplicationPaymentsProvider(applicationId),
            );
            await ref.read(
              admissionApplicationPaymentsProvider(applicationId).future,
            );
          },
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Application Fee',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _money(summary.applicationFee),
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const Divider(height: 28),
                      _AmountRow(
                        label: 'Total Paid',
                        amount: _money(summary.totalPaid),
                      ),
                      _AmountRow(
                        label: 'Remaining Balance',
                        amount: _money(summary.balance),
                      ),
                      _AmountRow(
                        label: 'Payment Status',
                        amount: summary.paymentStatus.replaceAll('_', ' '),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (summary.balance > 0)
                FilledButton.icon(
                  onPressed: () => _startPayment(
                    context,
                    ref,
                    summary.balance,
                  ),
                  icon: const Icon(Icons.payment),
                  label: Text(
                    'Pay ${_money(summary.balance)}',
                  ),
                ),
              const SizedBox(height: 24),
              Text(
                'Payment History',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 10),
              if (summary.payments.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(
                      child: Text('No payment records available.'),
                    ),
                  ),
                )
              else
                ...summary.payments.map(
                  (payment) => _PaymentCard(payment: payment),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AmountRow extends StatelessWidget {
  final String label;
  final String amount;

  const _AmountRow({
    required this.label,
    required this.amount,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(
            amount,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _PaymentCard extends StatelessWidget {
  final AdmissionPaymentModel payment;

  const _PaymentCard({required this.payment});

  Color _color() {
    switch (payment.status) {
      case 'SUCCESS':
        return Colors.green;
      case 'FAILED':
        return Colors.red;
      case 'REFUNDED':
        return Colors.blue;
      default:
        return Colors.orange;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _color();

    return Card(
      child: ListTile(
        leading: Icon(
          payment.isSuccessful
              ? Icons.check_circle
              : payment.isFailed
                  ? Icons.cancel
                  : Icons.pending,
          color: color,
        ),
        title: Text('₹${payment.amount.toStringAsFixed(2)}'),
        subtitle: Text(
          [
            'Status: ${payment.status}',
            if (payment.transactionId != null)
              'Transaction: ${payment.transactionId}',
            if (payment.createdAt != null)
              'Date: ${payment.createdAt!.toLocal()}',
          ].join('\n'),
        ),
        isThreeLine: true,
        trailing: Text(
          payment.status,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.bold,
            fontSize: 11,
          ),
        ),
      ),
    );
  }
}
