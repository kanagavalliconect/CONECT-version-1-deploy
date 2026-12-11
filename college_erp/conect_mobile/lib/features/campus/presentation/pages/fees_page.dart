import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/conect_card.dart';
import '../providers/campus_providers.dart';

class FeesPage extends ConsumerWidget {
  const FeesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feesAsync = ref.watch(feesProvider);

    return Scaffold(
      appBar: AppBar(
        foregroundColor: AppColors.textOnPrimary,
        backgroundColor: AppColors.primary,title: const Text('Online Fees'),),
      body: feesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('Failed to load fees', style: TextStyle(color: Colors.red)),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: () => ref.invalidate(feesProvider),
                child: const Text('Retry'),
              )
            ],
          ),
        ),
        data: (data) {
          final fees = data['fees'] as List<FeeModel>;
          final int pending = data['pending'] as int;
          final int overdue = data['overdue'] as int;

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(feesProvider),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // ─── TOTALS ───
                Row(
                  children: [
                    _totalCard('Pending', '₹$pending', AppColors.warning),
                    const SizedBox(width: 12),
                    _totalCard('Overdue', '₹$overdue', AppColors.danger),
                  ],
                ),
                const SizedBox(height: 24),
                const Text('Fee Receipts', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),

                // ─── LIST ───
                if (fees.isEmpty)
                  const Center(child: Padding(padding: EdgeInsets.all(32), child: Text('No fee records found.')))
                else
                  ...fees.map((fee) {
                    final isPaid = fee.status == 'PAID';
                    final color = isPaid ? AppColors.success : (fee.status == 'OVERDUE' ? AppColors.danger : AppColors.warning);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: ConectCard(
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: color.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(isPaid ? Icons.check_circle : Icons.receipt_long, color: color),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(fee.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                  Text(
                                    '${isPaid ? "Paid" : "Due"} · ${DateFormat('dd MMM yyyy').format(fee.dueDate)}',
                                    style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                                  ),
                                ],
                              ),
                            ),
                            Text('₹${fee.amount}', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: color)),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _totalCard(String label, String amount, Color color) {
    return Expanded(
      child: ConectCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: AppColors.textMuted, fontSize: 12, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Text(amount, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color)),
          ],
        ),
      ),
    );
  }
}