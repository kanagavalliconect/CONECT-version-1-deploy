import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/admin_fees_provider.dart';
import '../../providers/reports_provider.dart';

class TransactionsReportPage extends ConsumerStatefulWidget {
  const TransactionsReportPage({super.key});

  @override
  ConsumerState<TransactionsReportPage> createState() =>
      _TransactionsReportPageState();
}

class _TransactionsReportPageState extends ConsumerState<TransactionsReportPage> {
  late DateTimeRange _range;
  bool _downloading = false;

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    _range = DateTimeRange(
      start: DateTime(today.year, today.month, 1),
      end: DateTime(today.year, today.month, today.day),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final args = (from: _range.start, to: _range.end);
    final report = ref.watch(feeTransactionsReportProvider(args));
    final dateLabel =
        '${DateFormat.yMMMd().format(_range.start)} – ${DateFormat.yMMMd().format(_range.end)}';

    return Scaffold(
      backgroundColor: t.background,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: t.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Transactions between selected dates',
                      style: TextStyle(
                          color: t.textPrimary, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(
                      child: Text(dateLabel,
                          style: TextStyle(color: t.textMuted, fontSize: 13)),
                    ),
                    OutlinedButton.icon(
                      onPressed: _selectRange,
                      icon: const Icon(Icons.date_range_rounded, size: 18),
                      label: const Text('Select dates'),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _downloading ? null : _downloadReport,
                      icon: _downloading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.download_rounded),
                      label: Text(
                          _downloading ? 'Preparing download…' : 'Download Excel'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: report.when(
              loading: () => Center(
                  child: CircularProgressIndicator(color: t.primary)),
              error: (error, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.error_outline, color: t.danger, size: 40),
                    const SizedBox(height: 8),
                    Text('Unable to load transactions',
                        style: TextStyle(
                            color: t.textPrimary, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () => ref.invalidate(
                          feeTransactionsReportProvider(args)),
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Try again'),
                    ),
                  ]),
                ),
              ),
              data: (data) {
                final items = (data['items'] as List? ?? const [])
                    .map((item) => Map<String, dynamic>.from(item as Map))
                    .toList();
                final total = (data['totalAmount'] as num?)?.toInt() ?? 0;
                final count = (data['totalTransactions'] as num?)?.toInt() ??
                    items.length;
                return RefreshIndicator(
                  color: t.primary,
                  onRefresh: () async =>
                      ref.invalidate(feeTransactionsReportProvider(args)),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    children: [
                      _summary(t, total, count),
                      const SizedBox(height: 12),
                      if (items.isEmpty)
                        _empty(t)
                      else ...[
                        Text('Transactions',
                            style: TextStyle(
                                color: t.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.w800)),
                        const SizedBox(height: 8),
                        ...items.map((item) => _transaction(t, item)),
                      ],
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

  Future<void> _selectRange() async {
    final today = DateTime.now();
    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(today.year, today.month, today.day),
      initialDateRange: _range,
      helpText: 'Select transaction dates',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context).colorScheme.copyWith(
                primary: ref.read(themeTokensProvider).primary,
              ),
        ),
        child: child!,
      ),
    );
    if (selected != null && mounted) {
      setState(() => _range = DateTimeRange(
            start: DateTime(
                selected.start.year, selected.start.month, selected.start.day),
            end: DateTime(
                selected.end.year, selected.end.month, selected.end.day),
          ));
    }
  }

  Future<void> _downloadReport() async {
    setState(() => _downloading = true);
    try {
      await ReportDownloader.downloadAndShare(
        endpoint: '/admin/fees/payments/report/export',
        filename:
            'date-wise-transactions-${DateFormat('yyyyMMdd').format(_range.start)}-${DateFormat('yyyyMMdd').format(_range.end)}.xlsx',
        queryParameters: {
          'from': _dayStart(_range.start).toUtc().toIso8601String(),
          'to': _dayStart(_range.end.add(const Duration(days: 1)))
              .toUtc()
              .toIso8601String(),
        },
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not download report: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  DateTime _dayStart(DateTime date) => DateTime(date.year, date.month, date.day);

  Widget _summary(ThemeTokens t, int total, int count) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: t.primary, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          const Icon(Icons.account_balance_wallet_outlined,
              color: Colors.white, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Successful collections',
                      style: TextStyle(color: Colors.white70, fontSize: 12)),
                  const SizedBox(height: 3),
                  Text('₹${NumberFormat.decimalPattern('en_IN').format(total)}',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w900)),
                ]),
          ),
          Text('$count transactions',
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w700)),
        ]),
      );

  Widget _transaction(ThemeTokens t, Map<String, dynamic> item) {
    final paidAt = DateTime.tryParse(item['paidAt']?.toString() ?? '');
    final amount = (item['amount'] as num?)?.toInt() ?? 0;
    final classLabel = item['classLabel']?.toString() ?? '';
    final subtitle = <String>[
      if (classLabel.isNotEmpty) classLabel,
      item['paymentMode']?.toString() ?? 'OTHER',
      if (paidAt != null)
        DateFormat.yMMMd().add_jm().format(paidAt.toLocal()),
    ].join(' · ');
    return Card(
      color: t.surface,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: t.border)),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: t.success.withOpacity(0.12),
          child: Icon(Icons.check_rounded, color: t.success),
        ),
        title: Text(item['studentName']?.toString() ?? 'Student',
            style: TextStyle(
                color: t.textPrimary, fontWeight: FontWeight.w800)),
        subtitle: Text(
          '${item['feeTitle'] ?? 'Fee payment'}\n$subtitle'
          '${(item['receiptNumber']?.toString() ?? '').isEmpty ? '' : '\nReceipt ${item['receiptNumber']}'}',
          style: TextStyle(color: t.textMuted, fontSize: 11),
        ),
        isThreeLine: true,
        trailing: Text('₹${NumberFormat.decimalPattern('en_IN').format(amount)}',
            style: TextStyle(
                color: t.success, fontWeight: FontWeight.w900, fontSize: 13)),
      ),
    );
  }

  Widget _empty(ThemeTokens t) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 42),
        child: Column(children: [
          Icon(Icons.receipt_long_outlined, color: t.textMuted, size: 42),
          const SizedBox(height: 10),
          Text('No successful transactions in this date range',
              textAlign: TextAlign.center,
              style: TextStyle(color: t.textMuted)),
        ]),
      );
}
