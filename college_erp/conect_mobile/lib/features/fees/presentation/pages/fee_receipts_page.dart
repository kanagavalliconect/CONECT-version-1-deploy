import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../../core/navigation/auto_refresh.dart';
import '../../data/fees_export.dart';
import '../../utils/receipt_pdf.dart';
import '../fees_providers.dart';

// ═══════════════════════════════════════════════════════════════════════════
//  FEE RECEIPTS PAGE — real data via FeesRepository.
//  Receipt list with search, status chips, summary and a receipt preview.
// ═══════════════════════════════════════════════════════════════════════════

class _C {
  static const Color primary = AppColors.primary;
  static const Color primaryDark = AppColors.secondary;
  static const Color primaryLight = AppColors.surfaceAlt;
  static const Color background = Color(0xFFFAF9FC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color success = Color(0xFF16834A);
  static const Color warning = Color(0xFFF59E0B);
  static const Color textPrimary = Color(0xFF1F1420);
  static const Color textMuted = Color(0xFF6B6472);
  static const Color border = Color(0xFFECE7EE);
  static const LinearGradient gradient = LinearGradient(
    colors: [primary, primaryDark],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

class FeeReceiptsPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const FeeReceiptsPage({super.key, this.collegeId});

  @override
  ConsumerState<FeeReceiptsPage> createState() => _FeeReceiptsPageState();
}

class _FeeReceiptsPageState extends ConsumerState<FeeReceiptsPage>
    with AutoRefreshOnResume<FeeReceiptsPage> {
  final TextEditingController _search = TextEditingController();

  String _statusFilter = 'All'; // All | Paid | Refunded

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String get _college =>
      widget.collegeId ?? ref.read(authProvider).user?.collegeId ?? '';

  @override
  void refreshOnResume() {
    final query = _search.text.trim().isEmpty ? null : _search.text.trim();
    final status = _statusFilter == 'All' ? null : _statusFilter;
    ref.invalidate(feesReceiptsProvider((
      collegeId: _college,
      search: query,
      status: status,
    )));
  }

  String _money(double v) {
    if (v >= 100000) return '₹${(v / 100000).toStringAsFixed(2)} L';
    final digits = v.round().toString();
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
      buf.write(digits[i]);
    }
    return '₹$buf';
  }

  Color _statusColor(String status) =>
      status == 'Refunded' ? _C.warning : _C.success;

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().isEmpty ? null : _search.text.trim();
    final status = _statusFilter == 'All' ? null : _statusFilter;
    final receiptsAsync = ref.watch(feesReceiptsProvider((
      collegeId: _college,
      search: query,
      status: status,
    )));

    return Scaffold(
      backgroundColor: _C.background,
      body: SafeArea(
        child: Column(
          children: [
            _header(),
            if (receiptsAsync.isLoading && receiptsAsync.hasValue)
              const LinearProgressIndicator(
                minHeight: 2,
                backgroundColor: Colors.transparent,
                color: _C.primary,
              ),
            _searchRow(),
            _statusChips(),
            Expanded(
              child: receiptsAsync.when(
                skipLoadingOnRefresh: true,
                loading: () => const Center(
                    child: CircularProgressIndicator(color: _C.primary)),
                error: (e, _) => _empty(
                  icon: Icons.error_outline_rounded,
                  title: 'Could not load',
                  subtitle: e.toString().replaceFirst('Exception: ', ''),
                  onRetry: () => ref.invalidate(feesReceiptsProvider((
                        collegeId: _college,
                        search: query,
                        status: status,
                      ))),
                ),
                data: (result) {
                  return Column(
                    children: [
                      _summaryCards(result.summary),
                      Expanded(
                        child: result.receipts.isEmpty
                            ? _empty(
                                icon: Icons.receipt_long_rounded,
                                title: 'No receipts',
                                subtitle:
                                    'Payments you collect will appear here.',
                                onRetry: null,
                              )
                            : _receiptList(result.receipts),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(8, 10, 16, 18),
      decoration: BoxDecoration(
        gradient: _C.gradient,
        borderRadius:
            const BorderRadius.vertical(bottom: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: _C.primary.withOpacity(0.28),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          ),
          const SizedBox(width: 4),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Fee Receipts',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900)),
                SizedBox(height: 3),
                Text('Payment Receipts & Records',
                    style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.16),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.receipt_long_rounded,
                color: Colors.white, size: 24),
          ),
        ],
      ),
    );
  }

  Widget _searchRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: _C.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _C.border),
        ),
        child: TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Search name, admission no. or receipt no.',
            border: InputBorder.none,
            prefixIcon: const Icon(Icons.search_rounded, color: _C.primary),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close_rounded,
                        size: 18, color: _C.textMuted),
                    onPressed: () => setState(() => _search.clear()),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _statusChips() {
    final chips = <List<String>>[
      ['All', 'All'],
      ['Paid', 'Paid'],
      ['Refunded', 'Refunded'],
    ];
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: chips.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final label = chips[i][0];
          final key = chips[i][1];
          final active = _statusFilter == key;
          return InkWell(
            onTap: () => setState(() => _statusFilter = key),
            borderRadius: BorderRadius.circular(20),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: active ? _C.primary : _C.surface,
                borderRadius: BorderRadius.circular(20),
                border:
                    Border.all(color: active ? _C.primary : _C.border),
              ),
              child: Text(label,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                      color: active ? Colors.white : _C.textPrimary)),
            ),
          );
        },
      ),
    );
  }

  Widget _summaryCards(ReceiptsSummary summary) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      child: Row(
        children: [
          _summaryCard('Total Paid', _money(summary.totalPaid),
              '${summary.paidCount} receipts', _C.success),
          const SizedBox(width: 12),
          _summaryCard('Total Refunded', _money(summary.totalRefunded),
              'Refunded', _C.warning),
        ],
      ),
    );
  }

  Widget _summaryCard(
      String label, String value, String sub, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _C.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _C.border),
          boxShadow: [
            BoxShadow(
              color: _C.primary.withOpacity(0.04),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    color == _C.warning
                        ? Icons.keyboard_return_rounded
                        : Icons.payments_rounded,
                    color: color,
                    size: 17,
                  ),
                ),
                const Spacer(),
                Text(sub,
                    style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: _C.textMuted)),
              ],
            ),
            const SizedBox(height: 10),
            Text(value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: _C.textPrimary)),
            const SizedBox(height: 2),
            Text(label,
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _C.textMuted)),
          ],
        ),
      ),
    );
  }

  Widget _receiptList(List<ReceiptRow> list) {
    return ListView.builder(
        padding: EdgeInsets.fromLTRB(
          16, 2, 16, 2 + MediaQuery.of(context).padding.bottom,
        ),
      itemCount: list.length,
      itemBuilder: (_, i) => _receiptCard(list[i]),
    );
  }

  Widget _receiptCard(ReceiptRow r) {
    final initials = r.name
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .map((w) => w.isEmpty ? '' : w[0].toUpperCase())
        .join();
    final isRefund = r.isRefunded;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _C.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _C.border),
        boxShadow: [
          BoxShadow(
            color: _C.primary.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: _C.primaryLight,
                child: Text(initials.isEmpty ? 'S' : initials,
                    style: const TextStyle(
                        color: _C.primary,
                        fontSize: 15,
                        fontWeight: FontWeight.w900)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: _C.textPrimary)),
                    const SizedBox(height: 2),
                    Text('${r.admissionNo} · ${r.course ?? ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _C.textMuted)),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: _statusColor(r.displayStatus).withOpacity(0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(r.displayStatus,
                    style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: _statusColor(r.displayStatus))),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: _C.background,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(Icons.receipt_rounded,
                    size: 15, color: _C.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(r.receiptNo,
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _C.textPrimary)),
                ),
                Text(
                    isRefund ? '-${_money(r.amount)}' : _money(r.amount),
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: isRefund ? _C.warning : _C.textPrimary)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _infoPill(Icons.payment_rounded, r.mode),
              const SizedBox(width: 8),
              _infoPill(Icons.event_rounded, _formatDate(r.paidAt)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                    r.reference != null && r.reference!.isNotEmpty
                        ? 'Ref: ${r.reference}'
                        : '',
                    style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: _C.textMuted)),
              ),
              InkWell(
                onTap: () => _openReceipt(r),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(
                    color: _C.primary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text('View',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800)),
                ),
              ),
              if (!r.isRefunded && r.status == 'SUCCESS') ...[
                const SizedBox(width: 8),
                InkWell(
                  onTap: () => _openRefund(r),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 9),
                    decoration: BoxDecoration(
                      color: _C.warning.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _C.warning.withOpacity(0.4)),
                    ),
                    child: const Text('Refund',
                        style: TextStyle(
                            color: _C.warning,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800)),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _infoPill(IconData icon, String text) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: _C.background,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _C.border),
        ),
        child: Row(
          children: [
            Icon(icon, size: 14, color: _C.textMuted),
            const SizedBox(width: 6),
            Expanded(
              child: Text(text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: _C.textPrimary)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _empty(
      {required IconData icon,
      required String title,
      required String subtitle,
      VoidCallback? onRetry}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: _C.primaryLight,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Icon(icon, color: _C.primary, size: 34),
            ),
            const SizedBox(height: 16),
            Text(title,
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: _C.textPrimary)),
            const SizedBox(height: 6),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: _C.textMuted)),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onRetry,
                style: FilledButton.styleFrom(backgroundColor: _C.primary),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Retry'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _openReceipt(ReceiptRow r) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _ReceiptSheet(receipt: r),
    );
  }

  void _openRefund(ReceiptRow r) {
    showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _RefundSheet(receipt: r, collegeId: _college),
    ).then((refunded) {
      if (refunded == true && mounted) {
        ref.invalidate(feesReceiptsProvider((
          collegeId: _college,
          search: _search.text.trim().isEmpty ? null : _search.text.trim(),
          status: _statusFilter == 'All' ? null : _statusFilter,
        )));
      }
    });
  }
}

String _formatDate(String iso) {
  final dt = DateTime.tryParse(iso);
  if (dt == null) return '';
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];
  return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
}

class _ReceiptSheet extends ConsumerStatefulWidget {
  final ReceiptRow receipt;
  const _ReceiptSheet({required this.receipt});

  @override
  ConsumerState<_ReceiptSheet> createState() => _ReceiptSheetState();
}

class _ReceiptSheetState extends ConsumerState<_ReceiptSheet> {
  late final ReceiptRow receipt = widget.receipt;

  String _money(double v) {
    final digits = v.round().toString();
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
      buf.write(digits[i]);
    }
    return '₹$buf';
  }

  @override
  Widget build(BuildContext context) {
    final r = receipt;
    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.5,
      maxChildSize: 0.92,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: _C.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: ListView(
            controller: scrollController,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _C.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 20),
                decoration: BoxDecoration(
                  gradient: _C.gradient,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  children: [
                    const Icon(Icons.receipt_long_rounded,
                        color: Colors.white, size: 34),
                    const SizedBox(height: 10),
                    Text(_money(r.amount),
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 30,
                            fontWeight: FontWeight.w900)),
                    const SizedBox(height: 4),
                    Text(r.receiptNo,
                        style: TextStyle(
                            color: Colors.white.withOpacity(0.85),
                            fontSize: 13,
                            fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              _row('Student Name', r.name),
              _row('Admission No.', r.admissionNo),
              _row('Course', r.course ?? '—'),
              _row('Payment Mode', r.mode),
              _row('Reference', (r.reference != null && r.reference!.isNotEmpty) ? r.reference! : '—'),
              _row('Date', _formatDate(r.paidAt)),
              _row('Status', r.displayStatus),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: const BorderSide(color: _C.border),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      icon: const Icon(Icons.close_rounded,
                          size: 18, color: _C.textMuted),
                      label: const Text('Close',
                          style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: _C.textPrimary)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _showDownloadOptions(r),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        backgroundColor: _C.primary,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      icon: const Icon(Icons.download_rounded, size: 18),
                      label: const Text('Download',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(label,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _C.textMuted)),
          ),
          Expanded(
            flex: 3,
            child: Text(value,
                textAlign: TextAlign.right,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: _C.textPrimary)),
          ),
        ],
      ),
    );
  }

  void _showDownloadOptions(ReceiptRow r) {
    final collegeId = ref.read(authProvider).user?.collegeId ?? '';
    final collegeName = ref.read(authProvider).user?.schoolName ?? 'College';
    final collectedBy = ref.read(authProvider).user?.name ?? 'Staff';

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: _C.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: _C.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text('Download Receipt',
                style: TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w900, color: _C.textPrimary)),
            const SizedBox(height: 4),
            Text(
              '${r.receiptNo} · ${r.name} · $_money(r.amount)',
              style: const TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w600, color: _C.textMuted),
            ),
            const SizedBox(height: 18),
            _downloadOption(
              icon: Icons.picture_as_pdf_rounded,
              title: 'PDF',
              subtitle: 'Printable receipt',
              color: const Color(0xFFE53935),
              onTap: () => _downloadPdf(ctx, r, collegeId, collegeName, collectedBy),
            ),
            const SizedBox(height: 10),
            _downloadOption(
              icon: Icons.table_chart_rounded,
              title: 'Excel',
              subtitle: 'CSV data export',
              color: const Color(0xFF2E7D32),
              onTap: () => _downloadExcel(ctx, r),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => Navigator.of(ctx).pop(),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  side: const BorderSide(color: _C.border),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                child: const Text('Cancel',
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: _C.textPrimary)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _downloadOption({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: _C.background,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _C.border),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: _C.textPrimary)),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _C.textMuted)),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_rounded,
                size: 18, color: _C.textMuted),
          ],
        ),
      ),
    );
  }

  Future<void> _downloadPdf(
      BuildContext ctx, ReceiptRow r, String collegeId, String collegeName,
      String collectedBy) async {
    final messenger = ScaffoldMessenger.of(ctx);
    try {
      final repo = ref.read(feesRepositoryProvider);
      final detail = await repo.getReceipt(collegeId: collegeId, id: r.id);
      await sharePdf(
        filename: 'receipt_${r.receiptNo}',
        title: 'Receipt ${r.receiptNo}',
        build: (pdf) async {
          return generateReceiptPdfBytes(
            receipt: detail,
            collegeName: collegeName,
            collegeAddress: '',
            collectedBy: collectedBy,
            pdf: pdf,
          );
        },
      );
      messenger.showSnackBar(
        SnackBar(content: Text('Receipt ${r.receiptNo} PDF exported')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('PDF export failed: $e')),
      );
    }
  }

  Future<void> _downloadExcel(BuildContext ctx, ReceiptRow r) async {
    final messenger = ScaffoldMessenger.of(ctx);
    try {
      await shareCsv(
        filename: 'receipt_${r.receiptNo}',
        headers: ['Field', 'Value'],
        rows: [
          ['Receipt No', r.receiptNo],
          ['Student Name', r.name],
          ['Admission No', r.admissionNo],
          ['Course', r.course ?? ''],
          ['Amount', _money(r.amount)],
          ['Payment Mode', r.mode],
          ['Reference', r.reference ?? ''],
          ['Date', _formatDate(r.paidAt)],
          ['Status', r.displayStatus],
        ],
      );
      messenger.showSnackBar(
        SnackBar(content: Text('Receipt ${r.receiptNo} Excel exported')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Export failed: $e')),
      );
    }
  }
}

// ── Refund sheet ───────────────────────────────────────────────────────────
class _RefundSheet extends ConsumerStatefulWidget {
  final ReceiptRow receipt;
  final String collegeId;
  const _RefundSheet({required this.receipt, required this.collegeId});

  @override
  ConsumerState<_RefundSheet> createState() => _RefundSheetState();
}

class _RefundSheetState extends ConsumerState<_RefundSheet> {
  late final TextEditingController _amount;
  final TextEditingController _reason = TextEditingController();
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _amount = TextEditingController(
        text: widget.receipt.amount.round().toString());
  }

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amt = double.tryParse(_amount.text) ?? 0;
    if (amt <= 0) {
      _toast('Enter a valid refund amount');
      return;
    }
    if (amt > widget.receipt.amount) {
      _toast('Cannot exceed original payment amount');
      return;
    }
    setState(() => _submitting = true);
    try {
      final repo = ref.read(feesRepositoryProvider);
      await repo.refundPayment(
        collegeId: widget.collegeId,
        receiptId: widget.receipt.id,
        amount: amt.round(),
        reason: _reason.text.trim().isEmpty ? null : _reason.text.trim(),
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) _toast(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: _C.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: _C.border,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Text('Refund Payment',
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: _C.textPrimary)),
          const SizedBox(height: 4),
          Text(
              '${widget.receipt.name} · ${widget.receipt.receiptNo} · ${_money(widget.receipt.amount)}',
              style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: _C.textMuted)),
          const SizedBox(height: 16),
          TextField(
            controller: _amount,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Refund amount',
              prefixText: '₹ ',
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _reason,
            decoration: InputDecoration(
              labelText: 'Reason (optional)',
              hintText: 'e.g. Duplicate payment, student dropped course',
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _submitting ? null : _submit,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 15),
                backgroundColor: _C.warning,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              child: _submitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Confirm Refund',
                      style: TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ),
    );
  }

  String _money(double v) {
    final digits = v.round().toString();
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
      buf.write(digits[i]);
    }
    return '₹$buf';
  }
}