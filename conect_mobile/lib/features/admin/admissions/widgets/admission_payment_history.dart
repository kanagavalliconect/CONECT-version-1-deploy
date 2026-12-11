
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/admissions_payment_provider.dart';

class AdmissionPaymentHistory extends ConsumerWidget {
  final String feeId;

  const AdmissionPaymentHistory({
    super.key,
    required this.feeId,
  });

  String formatDate(dynamic value) {
    if (value == null) return 'Not available';

    final date = DateTime.tryParse(value.toString());

    if (date == null) return 'Not available';

    final local = date.toLocal();

    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/'
        '${local.year} '
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(
      admissionPaymentHistoryProvider(feeId),
    );

    return Card(
      margin: const EdgeInsets.only(top: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Payment History',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),

            historyAsync.when(
              loading: () => const Center(
                child: CircularProgressIndicator(),
              ),
              error: (error, stack) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Unable to load payment history: $error'),
                  TextButton(
                    onPressed: () {
                      ref.invalidate(
                        admissionPaymentHistoryProvider(feeId),
                      );
                    },
                    child: const Text('Retry'),
                  ),
                ],
              ),
              data: (result) {
                final data = result is Map
                    ? result
                    : <String, dynamic>{};

                final rawPayments = data['payments'];

                final payments = rawPayments is List
                    ? rawPayments
                    : <dynamic>[];

                if (payments.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text('No payments recorded yet.'),
                  );
                }

                return Column(
                  children: payments.map<Widget>((item) {
                    if (item is! Map) {
                      return const SizedBox.shrink();
                    }

                    final payment =
                        Map<String, dynamic>.from(item);

                    final amount = payment['amount'] ?? 0;
                    final mode =
                        payment['paymentMode'] ?? 'Unknown';
                    final reference =
                        payment['receiptNumber'] ?? 'N/A';
                    final status =
                        payment['status'] ?? 'Unknown';
                    final remarks =
                        payment['remarks'] ?? '';
                    final paidAt = formatDate(
                      payment['paidAt'],
                    );

                    return Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Theme.of(context)
                              .dividerColor,
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.receipt_long,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '₹$amount',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                              Text(
                                status.toString(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: Colors.green,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text('Payment Mode: $mode'),
                          Text('Receipt: $reference'),
                          Text('Payment Date: $paidAt'),

                          if (remarks.toString().isNotEmpty)
                            Text('Remarks: $remarks'),
                        ],
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
