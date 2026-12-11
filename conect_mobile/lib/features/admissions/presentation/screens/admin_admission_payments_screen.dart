
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/admission_payment_model.dart';
import '../providers/admission_payment_provider.dart';

class AdminAdmissionPaymentsScreen extends ConsumerStatefulWidget {
  final String academicYear;

  const AdminAdmissionPaymentsScreen({
    super.key,
    required this.academicYear,
  });

  @override
  ConsumerState<AdminAdmissionPaymentsScreen> createState() =>
      _AdminAdmissionPaymentsScreenState();
}

class _AdminAdmissionPaymentsScreenState
    extends ConsumerState<AdminAdmissionPaymentsScreen> {
  String _status = 'ALL';

  AdminPaymentFilter get _filter => AdminPaymentFilter(
        status: _status,
        academicYear: widget.academicYear,
      );

  static const _statuses = [
    'ALL',
    'INITIATED',
    'PENDING',
    'SUCCESS',
    'FAILED',
    'REFUNDED',
  ];

  @override
  Widget build(BuildContext context) {
    final payments = ref.watch(adminAdmissionPaymentsProvider(_filter));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admission Payments'),
        actions: [
          IconButton(
            onPressed: () {
              ref.invalidate(adminAdmissionPaymentsProvider(_filter));
            },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: DropdownButtonFormField<String>(
              value: _status,
              decoration: const InputDecoration(
                labelText: 'Payment Status',
                border: OutlineInputBorder(),
              ),
              items: _statuses.map((status) {
                return DropdownMenuItem(
                  value: status,
                  child: Text(
                    status == 'ALL'
                        ? 'All Payments'
                        : status.replaceAll('_', ' '),
                  ),
                );
              }).toList(),
              onChanged: (value) {
                if (value != null) setState(() => _status = value);
              },
            ),
          ),
          Expanded(
            child: payments.when(
              loading: () => const Center(
                child: CircularProgressIndicator(),
              ),
              error: (error, stack) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Unable to load payments'),
                      const SizedBox(height: 8),
                      Text(
                        error.toString(),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: () {
                          ref.invalidate(
                            adminAdmissionPaymentsProvider(_filter),
                          );
                        },
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (items) {
                if (items.isEmpty) {
                  return const Center(
                    child: Text('No payment records found.'),
                  );
                }

                final collected = items
                    .where((item) => item.status == 'SUCCESS')
                    .fold<double>(
                      0,
                      (sum, item) => sum + item.amount,
                    );

                final pending = items
                    .where((item) =>
                        item.status == 'PENDING' ||
                        item.status == 'INITIATED')
                    .fold<double>(
                      0,
                      (sum, item) => sum + item.amount,
                    );

                return RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(
                      adminAdmissionPaymentsProvider(_filter),
                    );
                    await ref.read(
                      adminAdmissionPaymentsProvider(_filter).future,
                    );
                  },
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _SummaryCard(
                              title: 'Collected',
                              amount: collected,
                              icon: Icons.check_circle_outline,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _SummaryCard(
                              title: 'Pending',
                              amount: pending,
                              icon: Icons.pending_outlined,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Payment Records (${items.length})',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 10),
                      ...items.map(
                        (payment) => _AdminPaymentTile(payment: payment),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String title;
  final double amount;
  final IconData icon;

  const _SummaryCard({
    required this.title,
    required this.amount,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon),
            const SizedBox(height: 10),
            Text(
              '₹${amount.toStringAsFixed(2)}',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            Text(title),
          ],
        ),
      ),
    );
  }
}

class _AdminPaymentTile extends StatelessWidget {
  final AdmissionPaymentModel payment;

  const _AdminPaymentTile({required this.payment});

  Color get _statusColor {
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
    return Card(
      child: ListTile(
        leading: const CircleAvatar(
          child: Icon(Icons.receipt_long_outlined),
        ),
        title: Text(
          '₹${payment.amount.toStringAsFixed(2)}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          [
            'Application: ${payment.applicationId}',
            'Payment ID: ${payment.id}',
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
            color: _statusColor,
            fontWeight: FontWeight.bold,
            fontSize: 11,
          ),
        ),
      ),
    );
  }
}
