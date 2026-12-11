import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/theme_tokens.dart';
import '../providers/admin_analytics_provider.dart';

class FeeInstallmentsPage extends ConsumerWidget {
  final String feeId;
  const FeeInstallmentsPage({super.key, required this.feeId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(feeInstallmentsProvider(feeId));

    return Scaffold(
      backgroundColor: t.background,
      appBar: AppBar(
        title: Text('Fee Details',
            style:
                TextStyle(fontWeight: FontWeight.w800, color: t.textOnPrimary)),
        backgroundColor: t.primary,
        foregroundColor: t.textOnPrimary,
        elevation: 0,
      ),
      body: async.when(
        loading: () =>
            Center(child: CircularProgressIndicator(color: t.primary)),
        error: (e, _) =>
            Center(child: Text('$e', style: TextStyle(color: t.danger))),
        data: (d) {
          final installments = (d['installments'] as List?) ?? [];
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: t.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: t.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(d['title'] ?? '',
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: t.textPrimary)),
                      const SizedBox(height: 4),
                      Text('Student: ${d['studentName']}',
                          style: TextStyle(fontSize: 13, color: t.textMuted)),
                      const SizedBox(height: 8),
                      Text('Total: ₹${d['totalAmount']}',
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: t.primary)),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Text('Installments',
                    style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: t.textPrimary)),
                const SizedBox(height: 10),
                if (installments.isEmpty)
                  Center(
                      child: Text('No installments set',
                          style: TextStyle(color: t.textMuted)))
                else
                  ...installments.map((i) {
                    final status = i['status'] as String? ?? 'PENDING';
                    final color = status == 'PAID'
                        ? t.success
                        : status == 'OVERDUE'
                            ? t.danger
                            : t.warning;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: t.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: t.border),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 6,
                            height: 40,
                            decoration: BoxDecoration(
                                color: color,
                                borderRadius: BorderRadius.circular(3)),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('₹${i['amount']}',
                                    style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: t.textPrimary)),
                                Text(
                                    'Due: ${DateFormat.yMMMd().format(DateTime.parse(i['dueDate']))}',
                                    style: TextStyle(
                                        fontSize: 11, color: t.textMuted)),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: color.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(status,
                                style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: color)),
                          ),
                        ],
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
}
