import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:conect_college_erp/core/theme/app_colors.dart';
import '../data/fees_models.dart';
import '../utils/receipt_pdf.dart';

Future<void> showReceiptPreview({
  required BuildContext context,
  required ReceiptDetail receipt,
  required String collegeName,
  required String collegeAddress,
  required String collectedBy,
}) async {
  try {
    final bytes = await generateReceiptPdfBytes(
      receipt: receipt,
      collegeName: collegeName,
      collegeAddress: collegeAddress,
      collectedBy: collectedBy,
    );

    if (!context.mounted) return;

    await showDialog<void>(
      context: context,
      builder: (ctx) => _ReceiptPreviewDialog(
        receipt: receipt,
        pdfBytes: bytes,
      ),
    );
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Receipt PDF failed: ${e.toString().replaceFirst('Exception: ', '')}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
}

class _ReceiptPreviewDialog extends StatefulWidget {
  final ReceiptDetail receipt;
  final Uint8List pdfBytes;
  const _ReceiptPreviewDialog({
    required this.receipt,
    required this.pdfBytes,
  });

  @override
  State<_ReceiptPreviewDialog> createState() => _ReceiptPreviewDialogState();
}

class _ReceiptPreviewDialogState extends State<_ReceiptPreviewDialog> {
  bool _printing = false;
  bool _sharing = false;

  Future<void> _handlePrint() async {
    setState(() => _printing = true);
    try {
      await Printing.layoutPdf(
        onLayout: (format) async => widget.pdfBytes,
      );
    } catch (_) {
      // ignore - user may have cancelled
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  Future<void> _handleShare() async {
    setState(() => _sharing = true);
    try {
      await Printing.sharePdf(
        bytes: widget.pdfBytes,
        filename: 'receipt_${widget.receipt.receiptNo}.pdf',
      );
    } catch (_) {
      // ignore
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final amountText = _money(widget.receipt.amount);
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 720),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(20),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.receipt_long_rounded,
                          color: Colors.white, size: 24),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Fee Receipt',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900)),
                            Text(
                              'Receipt No: ${widget.receipt.receiptNo}',
                              style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _row('Student', widget.receipt.name),
                  _row('Admission No', widget.receipt.admissionNo ?? '—'),
                  _row('Course / Semester',
                      '${widget.receipt.course ?? '—'} · ${widget.receipt.semester ?? '—'}'),
                  _row('Academic Year', widget.receipt.academicYear ?? '—'),
                  _row('Payment Mode', widget.receipt.mode),
                  _row('Transaction ID', widget.receipt.reference ?? '—'),
                  _row('Date', widget.receipt.paidAt),
                  _row('Status', widget.receipt.status),
                  _row('Collected By', widget.receipt.collectedBy ?? '—'),
                  const Divider(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Amount Paid',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF1F1420))),
                      Text(amountText,
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: AppColors.primary)),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: _actionButton(
                          label: 'Print',
                          icon: Icons.print_rounded,
                          loading: _printing,
                          onPressed: _handlePrint,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _actionButton(
                          label: 'Share',
                          icon: Icons.share_rounded,
                          loading: _sharing,
                          onPressed: _handleShare,
                          color: Colors.green,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _actionButton(
                          label: 'Done',
                          icon: Icons.check_rounded,
                          loading: false,
                          onPressed: () => Navigator.of(context).pop(),
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF6B6472)),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1F1420)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionButton({
    required String label,
    required IconData icon,
    required bool loading,
    required VoidCallback onPressed,
    required Color color,
  }) {
    return FilledButton(
      onPressed: loading ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 12),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12)),
      ),
      child: loading
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: Colors.white),
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 16),
                const SizedBox(width: 6),
                Text(label,
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w800)),
              ],
            ),
    );
  }
}

String _money(double v) {
  final digits = v.round().toString();
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final posFromRight = digits.length - 1 - i;
    if (i > 0) {
      final addComma = (posFromRight == 3) ||
          (posFromRight > 3 && (posFromRight - 3) % 2 == 0);
      if (addComma) buf.write(',');
    }
    buf.write(digits[i]);
  }
  return '₹$buf';
}
