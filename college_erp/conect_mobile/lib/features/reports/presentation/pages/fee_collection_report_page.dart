import 'package:flutter/material.dart';
import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../fees/presentation/fees_providers.dart';
import '../widgets/report_shared_widgets.dart';
import '../widgets/report_filter_popup.dart';
import '../../data/report_pdf_export.dart';

class FeeCollectionReportPage extends ConsumerStatefulWidget {
  const FeeCollectionReportPage({super.key});

  @override
  ConsumerState<FeeCollectionReportPage> createState() => _FeeCollectionReportPageState();
}

class _FeeCollectionReportPageState extends ConsumerState<FeeCollectionReportPage> {
  String? _academicYear;
  String? _department;
  String? _course;
  int? _semester;
  String? _feeType;
  String? _status;
  String? _fromDate;
  String? _toDate;
  String? _student;
  String _groupBy = 'date';
  int _page = 1;
  int _limit = 50;

  ({String collegeId, String? academicYear, String? department, String? course, int? semester, String? feeType, String? fromDate, String? toDate, String? status, int? page, int? limit, String? sortBy, String? sortOrder}) _buildFilters() => (
    collegeId: ref.read(authProvider).user?.collegeId ?? '',
    academicYear: _academicYear,
    department: _department,
    course: _course,
    semester: _semester,
    feeType: _feeType,
    fromDate: _fromDate,
    toDate: _toDate,
    status: _status,
    page: _page,
    limit: _limit,
    sortBy: 'paidAt',
    sortOrder: 'desc',
  );

  Future<void> _openFilterPopup() async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => ReportFilterPopup(
        collegeId: ref.read(authProvider).user?.collegeId ?? '',
        initial: (
          academicYear: _academicYear,
          department: _department,
          course: _course,
          semester: _semester,
          feeType: _feeType,
          fromDate: _fromDate,
          toDate: _toDate,
          student: _student,
          status: _status,
          groupBy: _groupBy,
        ),
      ),
    );
    if (result != null) {
      setState(() {
        _academicYear = result['academicYear'];
        _department = result['department'];
        _course = result['course'];
        _semester = result['semester'] is int ? result['semester'] : (result['semester'] == null ? null : int.tryParse(result['semester'].toString()));
        _feeType = result['feeType'];
        _status = result['status'];
        _fromDate = result['fromDate'];
        _toDate = result['toDate'];
        _student = result['student'];
        _groupBy = result['groupBy'] ?? 'date';
        _page = 1;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final collegeId = ref.watch(authProvider).user?.collegeId ?? '';
    final collegeName = ref.watch(authProvider).user?.collegeName ?? 'MIT College';
    final args = _buildFilters();
    final reportAsync = ref.watch(feeCollectionReportProvider(args));

    return Scaffold(
      backgroundColor: ReportColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: const Text('Fee Collection Report', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(icon: const Icon(Icons.filter_list_rounded), onPressed: _openFilterPopup, tooltip: 'Filters'),
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: () => reportAsync.whenData((r) => _confirmExportPdf(context, r)),
          ),
          IconButton(icon: const Icon(Icons.refresh), onPressed: () => ref.invalidate(feeCollectionReportProvider(args))),
        ],
      ),
      body: reportAsync.when(
        data: (r) => _buildBody(context, r, collegeId, collegeName),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('Failed to load report', style: TextStyle(color: Colors.red)),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: () => ref.invalidate(feeCollectionReportProvider(args)),
                child: const Text('Retry'),
              )
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, FeeCollectionReport r, String collegeId, String collegeName) {
    final receipts = r.receipts;
    final total = r.totalCollected;

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(feeCollectionReportProvider(_buildFilters())),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ReportHeader(
              reportTitle: 'Fee Collection Report',
              subtitle: '${_groupBy.toUpperCase()} wise | Period: ${_fromDate ?? 'All'} to ${_toDate ?? 'All'}',
              collegeName: collegeName,
            ),
            const SizedBox(height: 12),
            if (receipts.isEmpty)
              _emptyState('No collection records found')
            else ...[
              SummaryCardsRow(cards: [
                SummaryCardData(label: 'Total Receipts', value: '${receipts.length}'),
                SummaryCardData(label: 'Total Fees Collected', value: inr(total), valueColor: ReportColors.success),
                SummaryCardData(label: 'Average per Receipt', value: inr(total / receipts.length)),
                SummaryCardData(label: 'Highest Receipt', value: inr(receipts.map((e) => e.amount).reduce((a, b) => a > b ? a : b))),
              ]),
              const SizedBox(height: 16),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowColor: WidgetStateProperty.all(ReportColors.maroon),
                  headingTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                  columns: const [
                    DataColumn(label: Text('S.No')),
                    DataColumn(label: Text('Receipt No')),
                    DataColumn(label: Text('Date')),
                    DataColumn(label: Text('Student Name')),
                    DataColumn(label: Text('Roll No')),
                    DataColumn(label: Text('Department')),
                    DataColumn(label: Text('Course')),
                    DataColumn(label: Text('Sem')),
                    DataColumn(label: Text('Academic Year')),
                    DataColumn(label: Text('Fee Type')),
                    DataColumn(label: Text('Mode')),
                    DataColumn(label: Text('Amount')),
                  ],
                  rows: [
                    ...receipts.asMap().entries.map((e) {
                      final receipt = e.value;
                      return DataRow(
                        color: WidgetStateProperty.all(e.key.isEven ? Colors.white : ReportColors.maroonLight),
                        cells: [
                          DataCell(Text('${e.key + 1}')),
                          DataCell(Text(receipt.receiptNo)),
                          DataCell(Text(receipt.paidAt.split('T')[0])),
                          DataCell(Text(receipt.studentName)),
                          DataCell(Text(receipt.admissionNo ?? receipt.studentId)),
                          DataCell(Text('-')),
                          DataCell(Text('-')),
                          DataCell(Text(receipt.semester.toString())),
                          DataCell(Text(receipt.academicYear)),
                          DataCell(Text(receipt.feeType)),
                          DataCell(Text(receipt.mode)),
                          DataCell(Text(inr(receipt.amount), style: const TextStyle(fontWeight: FontWeight.w600))),
                        ],
                      );
                    }),
                    DataRow(
                      color: WidgetStateProperty.all(ReportColors.maroonLight),
                      cells: [
                        const DataCell(Text('')),
                        const DataCell(Text('')),
                        const DataCell(Text('')),
                        const DataCell(Text('Grand Total', style: TextStyle(fontWeight: FontWeight.bold))),
                        const DataCell(Text('')),
                        const DataCell(Text('')),
                        const DataCell(Text('')),
                        const DataCell(Text('')),
                        const DataCell(Text('')),
                        const DataCell(Text('')),
                        const DataCell(Text('')),
                        DataCell(Text(inr(total), style: const TextStyle(fontWeight: FontWeight.bold, color: ReportColors.maroon))),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SummarySection(
                title: 'By Fee Type',
                headers: ['Fee Type', 'Receipts', 'Amount'],
                rows: r.byFeeType.map((e) => [e.feeType, '${e.count}', inr(e.amount)]).toList()
                  ..add(['Total', '${receipts.length}', inr(total)]),
              ),
              const SizedBox(height: 12),
              SummarySection(
                title: 'By Payment Mode',
                headers: ['Mode', 'Receipts', 'Amount'],
                rows: r.byPaymentMode.map((e) => [e.mode, '${e.count}', inr(e.amount)]).toList()
                  ..add(['Total', '${receipts.length}', inr(total)]),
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
          const Icon(Icons.receipt_long, size: 64, color: ReportColors.maroon),
          const SizedBox(height: 16),
          Text(message, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ReportColors.maroon)),
          const Text('No fee collection records match the selected filters.', style: TextStyle(color: ReportColors.greyText)),
        ],
      ),
    );
  }

  Future<void> _confirmExportPdf(BuildContext context, FeeCollectionReport r) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Export PDF'),
        content: Text('Download "Fee Collection Report" as PDF for period ${_fromDate ?? 'All'} to ${_toDate ?? 'All'}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: ReportColors.maroon),
            child: const Text('Download'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      _exportPdf(context, r);
    }
  }

  Future<void> _exportPdf(BuildContext context, FeeCollectionReport r) async {
    final collegeName = ref.read(authProvider).user?.collegeName ?? 'MIT College';
    final rows = r.receipts.asMap().entries.map((e) {
      final receipt = e.value;
      return [
        '${e.key + 1}',
        receipt.receiptNo,
        receipt.paidAt.split('T')[0],
        receipt.studentName,
        receipt.admissionNo ?? receipt.studentId,
        '-',
        '-',
        receipt.semester.toString(),
        receipt.academicYear,
        receipt.feeType,
        receipt.mode,
        inr(receipt.amount),
      ];
    }).toList();
    rows.add(['', '', '', 'Grand Total', '', '', '', '', '', '', '', inr(r.totalCollected)]);

    await exportReportPdf(
      filename: 'fee_collection_report',
      title: 'Fee Collection Report',
      subtitle: '${_groupBy.toUpperCase()} wise | Period: ${_fromDate ?? 'All'} to ${_toDate ?? 'All'}',
      headers: ['S.No', 'Receipt No', 'Date', 'Student Name', 'Roll No', 'Department', 'Course', 'Sem', 'Academic Year', 'Fee Type', 'Mode', 'Amount'],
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
