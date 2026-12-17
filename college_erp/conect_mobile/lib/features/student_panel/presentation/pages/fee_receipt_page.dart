import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

import '../../../../core/utils/receipt_export.dart';
import '../../../../core/utils/receipt_pdf.dart';
import '../../../student/data/student_dashboard_model.dart';

/// Premium fee receipt with a downloadable PDF (share sheet).
/// Shows the college name, student details and the paid fee breakdown.
class FeeReceiptPage extends StatefulWidget {
  final StudentFeeItem item;
  final StudentProfile? profile;
  const FeeReceiptPage({super.key, required this.item, this.profile});

  @override
  State<FeeReceiptPage> createState() => _FeeReceiptPageState();
}

class _FeeReceiptPageState extends State<FeeReceiptPage> {
  bool _busy = false;

  bool get _isPaid =>
      widget.item.status.toUpperCase() == 'PAID' ||
      (widget.item.amount > 0 && widget.item.paidAmount >= widget.item.amount);

  String _inr(int amount) {
    final s = amount.toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return '₹$buf';
  }

  String get _receiptNo {
    final id = widget.item.id;
    return id.length > 8 ? id.substring(id.length - 8).toUpperCase() : id;
  }

  String _today() {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    final d = DateTime.now();
    return '${d.day.toString().padLeft(2, '0')} ${months[d.month - 1]} ${d.year}';
  }

  Future<void> _download() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await buildFeeReceiptPdf(
        item: widget.item,
        profile: widget.profile,
      );
      await exportReceipt(bytes, 'receipt_${_receiptNo}.pdf',
          mime: 'application/pdf');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Receipt PDF ready')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not create receipt: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final p = widget.profile;
    final college = (p?.college?.name.isNotEmpty ?? false)
        ? p!.college!.name
        : 'College';
    final studentName = (p?.name.isNotEmpty ?? false) ? p!.name : 'Student';
    final due = item.due;
    final color = _isPaid ? AppColors.success : AppColors.danger;

    return Scaffold(
      backgroundColor: AppColors.surfaceAlt,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: const Text('Fee Receipt',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      ),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            16, 16, 16, 16 + MediaQuery.of(context).padding.bottom,
          ),
        children: [
          Container(
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  // Header
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          AppColors.primary,
                          AppColors.primary,
                          AppColors.primaryLight
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Column(
                      children: [
                        const Icon(Icons.account_balance_rounded,
                            color: Colors.white, size: 30),
                        const SizedBox(height: 8),
                        Text(college,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w900)),
                        const SizedBox(height: 4),
                        const Text('FEE PAYMENT RECEIPT',
                            style: TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.2)),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      children: [
                        _row('Receipt No', _receiptNo),
                        _row('Date', _today()),
                        const Divider(height: 22, color: AppColors.border),
                        _row('Student', studentName),
                        if (p?.studentId != null && p!.studentId.isNotEmpty)
                          _row('Student ID', p.studentId),
                        const Divider(height: 22, color: AppColors.border),
                        _row('Fee Type', item.feeType),
                        _row('Academic Year', item.academicYear),
                        _row('Semester', '${item.semester}'),
                        const Divider(height: 22, color: AppColors.border),
                        _row('Total Amount', _inr(item.amount)),
                        _row('Paid Amount', _inr(item.paidAmount),
                            valueColor: AppColors.success),
                        _row('Balance Due', _inr(due),
                            valueColor: due > 0 ? AppColors.danger : AppColors.success),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: color.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            _isPaid ? 'PAID' : 'PENDING',
                            style: TextStyle(
                                color: color,
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    color: AppColors.surfaceAlt,
                    child: const Text(
                      'Computer-generated receipt · This is a system record.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textMuted),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _busy ? null : _download,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              icon: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.download_rounded, size: 20),
              label: Text(_busy ? 'Preparing…' : 'Download / Share Receipt',
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _row(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(label,
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMuted)),
          ),
          const SizedBox(width: 12),
          Text(value,
              style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: valueColor ?? AppColors.textPrimary)),
        ],
      ),
    );
  }
}
