import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:cross_file/cross_file.dart';
import 'package:file_saver/file_saver.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../../data/models/fee_models.dart';
import '../../providers/admin_fees_provider.dart';

class FeeReceiptPage extends ConsumerWidget {
  final String feeId;

  const FeeReceiptPage({
    super.key,
    required this.feeId,
  });

  String _currency(int amount) {
    return '₹${NumberFormat.decimalPattern('en_IN').format(amount)}';
  }

  String _receiptFileName(dynamic payment) {
    final receiptNumber = payment.receiptNumber?.toString().trim();

    final reference = receiptNumber != null && receiptNumber.isNotEmpty
        ? receiptNumber
        : payment.id.toString();

    final safeName = reference.replaceAll(
      RegExp(r'[^a-zA-Z0-9_-]'),
      '_',
    );

    return 'Conect_Receipt_$safeName.pdf';
  }

  String _shortId(String id) {
    if (id.isEmpty) return 'N/A';

    return id.length > 12
        ? id.substring(0, 12).toUpperCase()
        : id.toUpperCase();
  }

  // PRINT RECEIPT
  Future<void> _printReceipt(
    dynamic fee,
    dynamic payment,
  ) async {
    final bytes = await _generateReceiptPdf(fee, payment);

    await Printing.layoutPdf(
      onLayout: (_) async => bytes,
      name: _receiptFileName(payment),
    );
  }

  // SHARE RECEIPT
  Future<void> _shareReceipt(
    dynamic fee,
    dynamic payment,
  ) async {
    final bytes = await _generateReceiptPdf(fee, payment);

    await Share.shareXFiles(
      [
        XFile.fromData(
          bytes,
          mimeType: 'application/pdf',
          name: _receiptFileName(payment),
        ),
      ],
      text: 'Fee payment receipt - ${fee.student.name}',
    );
  }

  // DOWNLOAD RECEIPT

  Future<void> _downloadReceipt(
    BuildContext context,
    dynamic fee,
    dynamic payment,
  ) async {
    try {
      final bytes = await _generateReceiptPdf(fee, payment);

      final fileName = _receiptFileName(payment)
          .replaceAll(RegExp(r'\.pdf$', caseSensitive: false), '');

      await FileSaver.instance.saveFile(
        name: fileName,
        bytes: bytes,
        fileExtension: 'pdf',
        mimeType: MimeType.pdf,
      );

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Receipt PDF downloaded successfully.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e, stackTrace) {
      debugPrint('Download receipt error: $e');
      debugPrintStack(stackTrace: stackTrace);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Unable to download receipt: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // GENERATE PDF
  Future<Uint8List> _generateReceiptPdf(
    dynamic fee,
    dynamic payment,
  ) async {
    final pdf = pw.Document();

    final paymentDate = payment.paidAt ?? payment.createdAt;

    final receiptNumber = payment.receiptNumber?.toString().trim();

    final receiptReference = receiptNumber != null && receiptNumber.isNotEmpty
        ? receiptNumber
        : payment.id.toString();

    final currency = (int amount) =>
        'Rs. ${NumberFormat.decimalPattern('en_IN').format(amount)}';

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(35),
        build: (context) {
          return pw.Container(
            decoration: pw.BoxDecoration(
              border: pw.Border.all(
                color: PdfColors.grey400,
                width: 1.2,
              ),
            ),
            padding: const pw.EdgeInsets.all(25),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Center(
                  child: pw.Text(
                    fee.school.name,
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(
                      fontSize: 21,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
                pw.SizedBox(height: 6),
                if (fee.school.address.isNotEmpty)
                  pw.Center(
                    child: pw.Text(
                      fee.school.address,
                      textAlign: pw.TextAlign.center,
                      style: const pw.TextStyle(fontSize: 10),
                    ),
                  ),
                if (fee.school.phone.isNotEmpty)
                  pw.Center(
                    child: pw.Text(
                      'Phone: ${fee.school.phone}',
                      style: const pw.TextStyle(fontSize: 10),
                    ),
                  ),
                if (fee.school.email.isNotEmpty)
                  pw.Center(
                    child: pw.Text(
                      'Email: ${fee.school.email}',
                      style: const pw.TextStyle(fontSize: 10),
                    ),
                  ),
                pw.SizedBox(height: 20),
                pw.Divider(),
                pw.Center(
                  child: pw.Text(
                    'FEE PAYMENT RECEIPT',
                    style: pw.TextStyle(
                      fontSize: 17,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
                pw.SizedBox(height: 20),
                _pdfRow('Receipt Number', receiptReference),
                _pdfRow('Transaction ID', payment.id.toString()),
                _pdfRow('Payment Status', 'SUCCESS'),
                _pdfRow('Fee Title', fee.title),
                _pdfRow('Student Name', fee.student.name),
                _pdfRow(
                  'Admission Number',
                  fee.student.admissionNo.toString(),
                ),
                _pdfRow(
                  'Roll Number',
                  fee.student.rollNo.toString(),
                ),
                _pdfRow(
                  'Class',
                  fee.student.classLabel.toString(),
                ),
                _pdfRow(
                  'Payment Method',
                  payment.paymentMode?.toString() ?? 'Not specified',
                ),
                _pdfRow(
                  'Payment Date',
                  paymentDate == null
                      ? 'Not available'
                      : DateFormat('dd MMM yyyy, hh:mm a').format(paymentDate),
                ),
                if (payment.remarks?.toString().trim().isNotEmpty == true)
                  _pdfRow(
                    'Remarks',
                    payment.remarks.toString(),
                  ),
                pw.SizedBox(height: 20),
                pw.Divider(),
                pw.Container(
                  width: double.infinity,
                  padding: const pw.EdgeInsets.all(15),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.grey100,
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        'AMOUNT PAID',
                        style: pw.TextStyle(
                          fontSize: 14,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Text(
                        currency(payment.amount),
                        style: pw.TextStyle(
                          fontSize: 22,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                pw.Spacer(),
                pw.Divider(),
                pw.Center(
                  child: pw.Text(
                    'This is a system-generated receipt for a successful payment.',
                    textAlign: pw.TextAlign.center,
                    style: const pw.TextStyle(
                      fontSize: 9,
                      color: PdfColors.grey700,
                    ),
                  ),
                ),
                pw.SizedBox(height: 5),
                pw.Center(
                  child: pw.Text(
                    'Thank you.',
                    style: pw.TextStyle(
                      fontSize: 11,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    return pdf.save();
  }

  // PDF ROW
  pw.Widget _pdfRow(String label, String value) {
    if (value.trim().isEmpty) {
      return pw.SizedBox();
    }

    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 6),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 125,
            child: pw.Text(
              label,
              style: const pw.TextStyle(
                fontSize: 10,
                color: PdfColors.grey700,
              ),
            ),
          ),
          pw.Expanded(
            child: pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(feeDetailProvider(feeId));

    return Scaffold(
      backgroundColor: t.background,
      body: async.when(
        loading: () => Center(
          child: CircularProgressIndicator(color: t.primary),
        ),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              '$e',
              style: TextStyle(color: t.danger),
              textAlign: TextAlign.center,
            ),
          ),
        ),
        data: (fee) {
          final payments = fee.payments
              .where(
                (payment) => payment.status.toUpperCase() == 'SUCCESS',
              )
              .toList()
            ..sort((a, b) {
              final dateA = a.paidAt ?? a.createdAt;
              final dateB = b.paidAt ?? b.createdAt;

              if (dateA == null && dateB == null) return 0;
              if (dateA == null) return 1;
              if (dateB == null) return -1;

              return dateB.compareTo(dateA);
            });

          final totalPaid = fee.paidAmount;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _feeSummary(
                  t,
                  fee,
                  totalPaid,
                  payments.length,
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Icon(
                      Icons.receipt_long,
                      color: t.primary,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        'Individual Payment Receipts',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          color: t.textPrimary,
                        ),
                      ),
                    ),
                    Text(
                      '${payments.length}',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: t.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (payments.isEmpty)
                  _emptyReceipts(t)
                else
                  ...List.generate(
                    payments.length,
                    (index) => Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _receipt(
                        context,
                        t,
                        fee,
                        payments[index],
                        index,
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                if (fee.status.toUpperCase() != 'PAID')
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton.icon(
                      onPressed: () => _collect(
                        context,
                        ref,
                        t,
                        fee,
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: t.success,
                        foregroundColor: t.textOnPrimary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.payments),
                      label: const Text(
                        'Collect Payment',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  // FEE SUMMARY
  Widget _feeSummary(
    ThemeTokens t,
    dynamic fee,
    int totalPaid,
    int paymentCount,
  ) {
    final balance = (fee.amount - totalPaid).clamp(0, fee.amount).toInt();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            fee.title,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w900,
              color: t.textPrimary,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            fee.student.name,
            style: TextStyle(
              fontSize: 13,
              color: t.textMuted,
            ),
          ),
          const Divider(height: 24),
          _summaryRow(
            t,
            'Total Fee',
            _currency(fee.amount),
          ),
          _summaryRow(
            t,
            'Total Paid',
            _currency(totalPaid),
          ),
          _summaryRow(
            t,
            'Remaining Balance',
            _currency(balance),
          ),
          _summaryRow(
            t,
            'Successful Transactions',
            '$paymentCount',
          ),
        ],
      ),
    );
  }

  // SUMMARY ROW
  Widget _summaryRow(
    ThemeTokens t,
    String label,
    String value,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: t.textMuted,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: t.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  // INDIVIDUAL RECEIPT CARD
  Widget _receipt(
    BuildContext context,
    ThemeTokens t,
    dynamic fee,
    dynamic payment,
    int index,
  ) {
    final paymentDate = payment.paidAt ?? payment.createdAt;

    final receiptNumber = payment.receiptNumber?.toString().trim();

    final hasReceiptNumber = receiptNumber != null && receiptNumber.isNotEmpty;

    final receiptReference = hasReceiptNumber
        ? receiptNumber
        : 'Transaction ID: ${_shortId(payment.id)}';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: t.border,
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (fee.school.logoUrl != null && fee.school.logoUrl!.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: Image.network(
                    fee.school.logoUrl!,
                    width: 46,
                    height: 46,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _schoolIcon(t),
                  ),
                )
              else
                _schoolIcon(t),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fee.school.name,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: t.textPrimary,
                      ),
                    ),
                    if (fee.school.address.isNotEmpty)
                      Text(
                        fee.school.address,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: t.textMuted,
                        ),
                      ),
                    if (fee.school.phone.isNotEmpty)
                      Text(
                        fee.school.phone,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: t.textMuted,
                        ),
                      ),
                    if (fee.school.email.isNotEmpty)
                      Text(
                        fee.school.email,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: t.textMuted,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 28),
          Row(
            children: [
              Expanded(
                child: Text(
                  'PAYMENT RECEIPT',
                  style: TextStyle(
                    fontSize: 12,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.w900,
                    color: t.textMuted,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: t.success.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'SUCCESS',
                  style: TextStyle(
                    color: t.success,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _receiptRow(
            t,
            'Receipt No.',
            receiptReference,
          ),
          _receiptRow(
            t,
            'Receipt',
            '${index + 1}',
          ),
          _receiptRow(
            t,
            'Fee Title',
            fee.title,
          ),
          _receiptRow(
            t,
            'Student',
            fee.student.name,
          ),
          if (fee.student.admissionNo.isNotEmpty)
            _receiptRow(
              t,
              'Admission No.',
              fee.student.admissionNo,
            ),
          if (fee.student.rollNo.isNotEmpty)
            _receiptRow(
              t,
              'Roll Number',
              fee.student.rollNo,
            ),
          if (fee.student.classLabel.isNotEmpty)
            _receiptRow(
              t,
              'Class',
              fee.student.classLabel,
            ),
          if (paymentDate != null)
            _receiptRow(
              t,
              'Payment Date',
              DateFormat.yMMMd().add_jm().format(paymentDate),
            ),
          _receiptRow(
            t,
            'Payment Method',
            (payment.paymentMode?.toString().isNotEmpty ?? false)
                ? payment.paymentMode.toString()
                : 'Not specified',
          ),
          if (payment.remarks?.toString().trim().isNotEmpty == true)
            _receiptRow(
              t,
              'Remarks',
              payment.remarks.toString(),
            ),
          const Divider(height: 28),
          Row(
            children: [
              Expanded(
                child: Text(
                  'AMOUNT PAID',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: t.textMuted,
                  ),
                ),
              ),
              Text(
                _currency(payment.amount),
                style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w900,
                  color: t.success,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              // PRINT
              OutlinedButton.icon(
                onPressed: () async {
                  try {
                    await _printReceipt(fee, payment);
                  } catch (e) {
                    debugPrint('Print receipt error: $e');

                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Unable to print receipt: $e'),
                        ),
                      );
                    }
                  }
                },
                icon: const Icon(
                  Icons.print,
                  size: 17,
                ),
                label: const Text('Print'),
              ),

              // SHARE
              OutlinedButton.icon(
                onPressed: () async {
                  try {
                    await _shareReceipt(fee, payment);
                  } catch (e) {
                    debugPrint('Share receipt error: $e');

                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Unable to share receipt: $e'),
                        ),
                      );
                    }
                  }
                },
                icon: const Icon(
                  Icons.share,
                  size: 17,
                ),
                label: const Text('Share'),
              ),

              // DOWNLOAD PDF
              OutlinedButton.icon(
                onPressed: () => _downloadReceipt(
                  context,
                  fee,
                  payment,
                ),
                icon: const Icon(
                  Icons.download,
                  size: 17,
                ),
                label: const Text('Download PDF'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: t.background,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              'This is a system-generated receipt for this individual successful payment.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10.5,
                color: t.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // SCHOOL ICON
  Widget _schoolIcon(ThemeTokens t) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: t.primary.withOpacity(0.1),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Icon(
        Icons.school,
        color: t.primary,
      ),
    );
  }

  // RECEIPT ROW
  Widget _receiptRow(
    ThemeTokens t,
    String label,
    String value,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 105,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                color: t.textMuted,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: t.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // EMPTY RECEIPTS
  Widget _emptyReceipts(ThemeTokens t) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.border),
      ),
      child: Column(
        children: [
          Icon(
            Icons.receipt_long_outlined,
            size: 38,
            color: t.textMuted,
          ),
          const SizedBox(height: 10),
          Text(
            'No successful payments yet',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              color: t.textPrimary,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'A receipt will appear here after a successful payment.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: t.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  // COLLECT PAYMENT
  Future<void> _collect(
    BuildContext context,
    WidgetRef ref,
    ThemeTokens t,
    FeeDetailModel fee,
  ) async {
    final balance = (fee.amount - fee.paidAmount).clamp(0, fee.amount);
    if (balance <= 0) return;

    final amountController = TextEditingController(text: '$balance');
    final noteController = TextEditingController();
    final referenceController = TextEditingController();
    final bankController = TextEditingController();
    final chequeController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    var paymentMode = 'CASH';
    var paymentDate = DateTime.now();
    var showConfirmation = false;

    final details = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: t.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              18,
              20,
              MediaQuery.of(sheetContext).viewInsets.bottom + 20,
            ),
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!showConfirmation) ...[
                    Text('Record fee payment',
                        style: TextStyle(
                            color: t.textPrimary,
                            fontSize: 19,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 5),
                    Text('${fee.student.name} · ${fee.title}',
                        style: TextStyle(color: t.textMuted, fontSize: 12)),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: paymentMode,
                      decoration: const InputDecoration(
                        labelText: 'Payment method',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'CASH', child: Text('Cash')),
                        DropdownMenuItem(
                            value: 'BANK_TRANSFER',
                            child: Text('Bank transfer')),
                        DropdownMenuItem(
                            value: 'CHEQUE', child: Text('Cheque')),
                        DropdownMenuItem(
                            value: 'UPI', child: Text('UPI transfer')),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setSheetState(() => paymentMode = value);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: amountController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Amount collected',
                        prefixText: '₹ ',
                        helperText:
                            'Outstanding balance: ${_currency(balance)}',
                        border: const OutlineInputBorder(),
                      ),
                      validator: (value) {
                        final amount = int.tryParse(value?.trim() ?? '');
                        if (amount == null || amount <= 0)
                          return 'Enter a valid amount';
                        if (amount > balance)
                          return 'Amount exceeds the outstanding balance';
                        return null;
                      },
                    ),
                    if (paymentMode == 'BANK_TRANSFER' ||
                        paymentMode == 'CHEQUE') ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: bankController,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Bank name',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) => value?.trim().isEmpty == true
                            ? 'Enter the bank name'
                            : null,
                      ),
                    ],
                    if (paymentMode == 'BANK_TRANSFER' ||
                        paymentMode == 'UPI') ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: referenceController,
                        decoration: InputDecoration(
                          labelText: paymentMode == 'UPI'
                              ? 'UPI transaction reference'
                              : 'UTR / transaction reference',
                          border: const OutlineInputBorder(),
                        ),
                        validator: (value) => value?.trim().isEmpty == true
                            ? 'Enter the transaction reference'
                            : null,
                      ),
                    ],
                    if (paymentMode == 'CHEQUE') ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: chequeController,
                        decoration: const InputDecoration(
                          labelText: 'Cheque number',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) => value?.trim().isEmpty == true
                            ? 'Enter the cheque number'
                            : null,
                      ),
                    ],
                    if (paymentMode != 'CASH') ...[
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final selected = await showDatePicker(
                            context: sheetContext,
                            initialDate: paymentDate,
                            firstDate: DateTime(2000),
                            lastDate:
                                DateTime.now().add(const Duration(days: 1)),
                          );
                          if (selected != null) {
                            setSheetState(() => paymentDate = selected);
                          }
                        },
                        icon: const Icon(Icons.calendar_month_outlined),
                        label: Text(paymentMode == 'CHEQUE'
                            ? 'Cheque date · ${DateFormat.yMMMd().format(paymentDate)}'
                            : 'Transfer date · ${DateFormat.yMMMd().format(paymentDate)}'),
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: noteController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Remarks (optional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    if (paymentMode != 'CASH') ...[
                      const SizedBox(height: 10),
                      Text(
                        'This payment will remain pending and will not change the fee balance until it is verified.',
                        style: TextStyle(color: t.warning, fontSize: 12),
                      ),
                    ],
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () {
                          final form = formKey.currentState;
                          if (form == null || !form.validate()) return;
                          final amount =
                              int.tryParse(amountController.text.trim());
                          if (amount == null ||
                              amount <= 0 ||
                              amount > balance) {
                            return;
                          }
                          setSheetState(() => showConfirmation = true);
                        },
                        icon: const Icon(Icons.lock_outline_rounded),
                        label: const Text('Continue to confirmation'),
                      ),
                    ),
                    ] else ...[
                      Text(
                        paymentMode == 'CASH'
                            ? 'Confirm cash collection'
                            : 'Submit for verification',
                        style: TextStyle(
                          color: t.textPrimary,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '${_currency(int.tryParse(amountController.text.trim()) ?? 0)} via ${paymentMode.replaceAll('_', ' ')} for ${fee.student.name}.',
                        style: TextStyle(color: t.textMuted),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        paymentMode == 'CASH'
                            ? 'This will update the fee balance immediately.'
                            : 'This payment will remain pending. The balance will not change until it is verified.',
                        style: TextStyle(
                          color: paymentMode == 'CASH' ? t.textMuted : t.warning,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => setSheetState(
                                () => showConfirmation = false,
                              ),
                              child: const Text('Back to details'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton(
                              onPressed: () {
                                final amount = int.tryParse(
                                  amountController.text.trim(),
                                );
                                if (amount == null ||
                                    amount <= 0 ||
                                    amount > balance) {
                                  setSheetState(
                                    () => showConfirmation = false,
                                  );
                                  return;
                                }
                                Navigator.of(sheetContext)
                                    .pop<Map<String, dynamic>>({
                                  'amount': amount,
                                  'paymentMode': paymentMode,
                                  'note': noteController.text.trim(),
                                  'reference': referenceController.text.trim(),
                                  'bankName': bankController.text.trim(),
                                  'instrumentNumber': chequeController.text.trim(),
                                  'instrumentDate': paymentDate,
                                  'collectedAt': paymentDate,
                                });
                              },
                              child: Text(
                                paymentMode == 'CASH' ? 'Record cash' : 'Submit',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    // Keep the controllers alive while the modal route detaches its text fields.
    // They are local to this flow and become collectible when it completes.
    if (details == null || !context.mounted) return;

    final amount = details['amount'] as int?;
    final selectedPaymentMode = details['paymentMode'] as String?;
    if (amount == null || selectedPaymentMode == null) return;

    try {
      final repository = ref.read(adminFeesRepositoryProvider);
      final result = await repository.collect(
            feeId,
            amount: amount,
            paymentMode: selectedPaymentMode,
            note: details['note'] as String,
            reference: details['reference'] as String,
            bankName: details['bankName'] as String,
            instrumentNumber: details['instrumentNumber'] as String,
            instrumentDate: details['instrumentDate'] as DateTime,
            collectedAt: details['collectedAt'] as DateTime,
          );

      if (context.mounted) {
        ref.invalidate(feeDetailProvider(feeId));
        ref.invalidate(feesListProvider);
        ref.invalidate(feesDashboardProvider);
        ref.invalidate(pendingFeePaymentsProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['paymentStatus'] == 'SUCCESS'
                ? 'Cash payment recorded. Receipt is available.'
                : 'Payment submitted for verification. Balance is unchanged.'),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$e'),
          ),
        );
      }
    }
  }
}
