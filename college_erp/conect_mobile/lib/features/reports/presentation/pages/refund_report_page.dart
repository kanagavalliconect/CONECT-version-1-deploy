import 'package:flutter/material.dart';
import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../fees/presentation/fees_providers.dart';
import '../widgets/report_shared_widgets.dart';
import '../../data/report_pdf_export.dart';

class RefundReportPage extends ConsumerStatefulWidget {
  const RefundReportPage({super.key});

  @override
  ConsumerState<RefundReportPage> createState() => _RefundReportPageState();
}

class _RefundReportPageState extends ConsumerState<RefundReportPage> {
  String? _academicYear;
  String? _department;
  String? _course;
  int? _semester;
  String? _fromDate;
  String? _toDate;
  String? _status;
  int _page = 1;
  int _limit = 50;

  @override
  Widget build(BuildContext context) {
    final collegeId = ref.watch(authProvider).user?.collegeId ?? '';
    final reportAsync = ref.watch(refundReportProvider((
      collegeId: collegeId,
      academicYear: _academicYear,
      department: _department,
      course: _course,
      semester: _semester,
      feeType: null,
      fromDate: _fromDate,
      toDate: _toDate,
      status: _status,
      page: _page,
      limit: _limit,
      sortBy: 'createdAt',
      sortOrder: 'desc',
    )));

    return Scaffold(
      backgroundColor: ReportColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: const Text('Refund Report', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: () => reportAsync.whenData((r) => _exportPdf(context, r)),
          ),
          IconButton(icon: const Icon(Icons.refresh), onPressed: () => ref.invalidate(refundReportProvider)),
        ],
      ),
      body: reportAsync.when(
        data: (r) => _buildBody(context, r),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('Failed to load report', style: TextStyle(color: Colors.red)),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: () => ref.invalidate(refundReportProvider),
                child: const Text('Retry'),
              )
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, RefundReport r) {
    final rows = r.rows;
    final collegeName = ref.watch(authProvider).user?.collegeName ?? 'MIT College';
    final summary = r.summary;

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(refundReportProvider),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ReportHeader(
              reportTitle: 'Refund Report',
              subtitle: 'Period: ${_fromDate ?? 'All'} to ${_toDate ?? 'All'}',
              collegeName: collegeName,
            ),
            const SizedBox(height: 12),
            if (rows.isEmpty)
              _emptyState('No refund records found')
            else ...[
              SummaryCardsRow(cards: [
                SummaryCardData(label: 'Total Refunds', value: '${summary.totalRefunds}'),
                SummaryCardData(label: 'Gross Refund Amount', value: inr(summary.grossRefund), valueColor: ReportColors.warning),
                SummaryCardData(label: 'Deductions Retained', value: inr(summary.totalDeduction), valueColor: ReportColors.danger),
                SummaryCardData(label: 'Net Amount Refunded', value: inr(summary.netRefunded), valueColor: ReportColors.success),
              ]),
              const SizedBox(height: 16),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowColor: WidgetStateProperty.all(ReportColors.maroon),
                  headingTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                  columns: const [DataColumn(label: Text('S.No')), DataColumn(label: Text('Receipt No')), DataColumn(label: Text('Date')), DataColumn(label: Text('Student Name')), DataColumn(label: Text('Fee Type')), DataColumn(label: Text('Reason')), DataColumn(label: Text('Gross'), numeric: true), DataColumn(label: Text('Deduction'), numeric: true), DataColumn(label: Text('Net Refunded'), numeric: true), DataColumn(label: Text('Status'))],
                  rows: rows.asMap().entries.map((e) {
                    final row = e.value;
                    final statusColor = row.status == 'APPROVED' ? ReportColors.success : (row.status == 'REJECTED' ? ReportColors.danger : ReportColors.warning);
                    return DataRow(
                      color: WidgetStateProperty.all(e.key.isEven ? Colors.white : ReportColors.maroonLight),
                      cells: [
                        DataCell(Text('${e.key + 1}')),
                        DataCell(Text(row.receiptNo)),
                        DataCell(Text(row.createdAt.split('T')[0])),
                        DataCell(Text(row.studentName)),
                        DataCell(Text(row.feeType)),
                        DataCell(Text(row.reason)),
                        DataCell(Text(inr(row.grossRefund))),
                        DataCell(Text(inr(row.deduction), style: const TextStyle(color: ReportColors.danger))),
                        DataCell(Text(inr(row.netRefunded), style: const TextStyle(fontWeight: FontWeight.bold, color: ReportColors.success))),
                        DataCell(StatusChip(label: row.status, color: statusColor)),
                      ],
                    );
                  }).toList(),
                ),
              ),
              const SignatureFooter(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _emptyState(String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.money_off, size: 64, color: ReportColors.maroon),
          const SizedBox(height: 16),
          Text(message, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ReportColors.maroon)),
          const Text('No refund records match the selected filters.', style: TextStyle(color: ReportColors.greyText)),
        ],
      ),
    );
  }

  Future<void> _exportPdf(BuildContext context, RefundReport r) async {
    final collegeName = ref.read(authProvider).user?.collegeName ?? 'MIT College';
    final rows = r.rows.asMap().entries.map((e) {
      final row = e.value;
      return [
        '${e.key + 1}',
        row.receiptNo,
        row.createdAt.split('T')[0],
        row.studentName,
        row.feeType,
        row.reason,
        inr(row.grossRefund),
        inr(row.deduction),
        inr(row.netRefunded),
        row.status,
      ];
    }).toList();

    await exportReportPdf(
      filename: 'refund_report',
      title: 'Refund Report',
      subtitle: 'Period: ${_fromDate ?? 'All'} to ${_toDate ?? 'All'}',
      headers: ['S.No', 'Receipt No', 'Date', 'Student Name', 'Fee Type', 'Reason', 'Gross', 'Deduction', 'Net Refunded', 'Status'],
      rows: rows,
      collegeName: collegeName,
      academicYear: _academicYear ?? '2026-27',
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PDF exported successfully')),
      );
    }
  }
}
