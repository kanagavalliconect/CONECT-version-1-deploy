import 'package:flutter/material.dart';
import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../fees/presentation/fees_providers.dart';
import '../widgets/report_shared_widgets.dart';
import '../../data/report_pdf_export.dart';

class AdvancePaymentReportPage extends ConsumerStatefulWidget {
  const AdvancePaymentReportPage({super.key});

  @override
  ConsumerState<AdvancePaymentReportPage> createState() => _AdvancePaymentReportPageState();
}

class _AdvancePaymentReportPageState extends ConsumerState<AdvancePaymentReportPage> {
  String? _academicYear;
  String? _department;
  String? _course;
  int? _semester;
  String? _status;
  int _page = 1;
  int _limit = 50;

  @override
  Widget build(BuildContext context) {
    final collegeId = ref.watch(authProvider).user?.collegeId ?? '';
    final reportAsync = ref.watch(advancePaymentReportProvider((
      collegeId: collegeId,
      academicYear: _academicYear,
      department: _department,
      course: _course,
      semester: _semester,
      feeType: null,
      fromDate: null,
      toDate: null,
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
        title: const Text('Advance Payment Report', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: () => reportAsync.whenData((r) => _exportPdf(context, r)),
          ),
          IconButton(icon: const Icon(Icons.refresh), onPressed: () => ref.invalidate(advancePaymentReportProvider)),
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
                onPressed: () => ref.invalidate(advancePaymentReportProvider),
                child: const Text('Retry'),
              )
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, AdvancePaymentReport r) {
    final rows = r.rows;
    final collegeName = ref.watch(authProvider).user?.collegeName ?? 'MIT College';
    final summary = r.summary;

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(advancePaymentReportProvider),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ReportHeader(
              reportTitle: 'Advance Payment Report',
              subtitle: 'Academic Year: ${_academicYear ?? 'All'} | Status: ${_status ?? 'All'}',
              collegeName: collegeName,
            ),
            const SizedBox(height: 12),
            if (rows.isEmpty)
              _emptyState('No advance payment records found')
            else ...[
              SummaryCardsRow(cards: [
                SummaryCardData(label: 'Total Credited', value: inr(summary.totalAdvance)),
                SummaryCardData(label: 'Total Adjusted', value: inr(summary.totalCarriedForward), valueColor: ReportColors.success),
                SummaryCardData(label: 'Total Refunded', value: inr(summary.totalRefunded), valueColor: ReportColors.warning),
                SummaryCardData(label: 'Remaining Balance', value: inr(summary.totalRefundPending), valueColor: ReportColors.danger),
              ]),
              const SizedBox(height: 16),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowColor: WidgetStateProperty.all(ReportColors.maroon),
                  headingTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                  columns: const [
                    DataColumn(label: Text('S.No')),
                    DataColumn(label: Text('Student')),
                    DataColumn(label: Text('Fee Type')),
                    DataColumn(label: Text('Fee Due'), numeric: true),
                    DataColumn(label: Text('Amount Paid'), numeric: true),
                    DataColumn(label: Text('Advance'), numeric: true),
                    DataColumn(label: Text('Balance'), numeric: true),
                    DataColumn(label: Text('Status')),
                  ],
                  rows: rows.asMap().entries.map((e) {
                    final row = e.value;
                    final statusColor = row.status == 'PAID' ? ReportColors.success : ReportColors.warning;
                    return DataRow(
                      color: WidgetStateProperty.all(e.key.isEven ? Colors.white : ReportColors.maroonLight),
                      cells: [
                        DataCell(Text('${e.key + 1}')),
                        DataCell(Text(row.name)),
                        DataCell(Text(row.feeType)),
                        DataCell(Text(inr(row.feeDue))),
                        DataCell(Text(inr(row.amountPaid))),
                        DataCell(Text(inr(row.advanceExcess))),
                        DataCell(Text(inr(row.balance))),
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
          const Icon(Icons.account_balance_wallet, size: 64, color: ReportColors.maroon),
          const SizedBox(height: 16),
          Text(message, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ReportColors.maroon)),
          const Text('No advance payment records match the selected filters.', style: TextStyle(color: ReportColors.greyText)),
        ],
      ),
    );
  }

  Future<void> _exportPdf(BuildContext context, AdvancePaymentReport r) async {
    final collegeName = ref.read(authProvider).user?.collegeName ?? 'MIT College';
    final rows = r.rows.asMap().entries.map((e) {
      final row = e.value;
      return [
        '${e.key + 1}',
        row.name,
        row.feeType,
        inr(row.feeDue),
        inr(row.amountPaid),
        inr(row.advanceExcess),
        inr(row.balance),
        row.status,
      ];
    }).toList();

    await exportReportPdf(
      filename: 'advance_payment_report',
      title: 'Advance Payment Report',
      subtitle: 'Academic Year: ${_academicYear ?? 'All'} | Status: ${_status ?? 'All'}',
      headers: ['S.No', 'Student', 'Fee Type', 'Fee Due', 'Amount Paid', 'Advance', 'Balance', 'Status'],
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
