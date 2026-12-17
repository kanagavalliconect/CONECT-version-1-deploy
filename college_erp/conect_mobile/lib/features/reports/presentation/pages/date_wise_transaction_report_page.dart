import 'package:flutter/material.dart';
import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../fees/presentation/fees_providers.dart';
import '../widgets/report_shared_widgets.dart';
import '../widgets/report_filter_popup.dart';
import '../../data/report_pdf_export.dart';

class DateWiseTransactionReportPage extends ConsumerStatefulWidget {
  const DateWiseTransactionReportPage({super.key});

  @override
  ConsumerState<DateWiseTransactionReportPage> createState() => _DateWiseTransactionReportPageState();
}

class _DateWiseTransactionReportPageState extends ConsumerState<DateWiseTransactionReportPage> {
  String? _academicYear;
  String? _department;
  String? _course;
  int? _semester;
  String? _feeType;
  String? _fromDate;
  String? _toDate;
  String? _student;
  String? _status;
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
        _fromDate = result['fromDate'];
        _toDate = result['toDate'];
        _student = result['student'];
        _status = result['status'];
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
    final reportAsync = ref.watch(dateWiseTransactionReportProvider(args));

    return Scaffold(
      backgroundColor: ReportColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: const Text('Date-wise Transaction Report', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(icon: const Icon(Icons.filter_list_rounded), onPressed: _openFilterPopup, tooltip: 'Filters'),
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: () => reportAsync.whenData((r) => _confirmExportPdf(context, r)),
          ),
          IconButton(icon: const Icon(Icons.refresh), onPressed: () => ref.invalidate(dateWiseTransactionReportProvider(args))),
        ],
      ),
      body: reportAsync.when(
        data: (r) => _buildBody(context, r, collegeName),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('Failed to load report', style: TextStyle(color: Colors.red)),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: () => ref.invalidate(dateWiseTransactionReportProvider(args)),
                child: const Text('Retry'),
              )
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, DateWiseTransactionReport r, String collegeName) {
    final rows = r.rows;
    final dayWise = r.dayWise;
    final total = r.totalAmount;
    final txnCount = r.totalTransactions;

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(dateWiseTransactionReportProvider(_buildFilters())),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ReportHeader(
              reportTitle: 'Date-wise Transaction Report',
              subtitle: '${_groupBy.toUpperCase()} wise | Period: ${_fromDate ?? 'All'} to ${_toDate ?? 'All'}',
              collegeName: collegeName,
            ),
            const SizedBox(height: 12),
            if (rows.isEmpty)
              _emptyState('No transactions found')
            else ...[
              SummaryCardsRow(cards: [
                SummaryCardData(label: 'Collection Periods', value: '${dayWise.length}'),
                SummaryCardData(label: 'Total Transactions', value: '$txnCount'),
                SummaryCardData(label: 'Total Amount', value: inr(total), valueColor: ReportColors.success),
                SummaryCardData(label: 'Highest Collection', value: inr(dayWise.map((d) => d.amount).reduce((a, b) => a > b ? a : b))),
              ]),
              const SizedBox(height: 16),
              const Text('Collection Summary', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: ReportColors.maroon)),
              const SizedBox(height: 8),
              ...dayWise.map((d) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(backgroundColor: ReportColors.maroonLight, child: Icon(Icons.calendar_today_rounded, size: 16, color: ReportColors.maroon)),
                  title: Text(d.date, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  subtitle: Text('${d.count} transactions', style: const TextStyle(fontSize: 11, color: ReportColors.greyText)),
                  trailing: Text(inr(d.amount), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: ReportColors.success)),
                ),
              )),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: ReportColors.maroon, borderRadius: BorderRadius.circular(8)),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  const Text('Grand Total', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  Text(inr(total), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ]),
              ),
              const SizedBox(height: 16),
              const Text('Transaction Details', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: ReportColors.maroon)),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowColor: WidgetStateProperty.all(ReportColors.maroon),
                  headingTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                  columns: const [DataColumn(label: Text('Receipt No')), DataColumn(label: Text('Date')), DataColumn(label: Text('Time')), DataColumn(label: Text('Student')), DataColumn(label: Text('Fee Type')), DataColumn(label: Text('Mode')), DataColumn(label: Text('Amount'), numeric: true), DataColumn(label: Text('Status'))],
                  rows: rows.asMap().entries.map((e) {
                    final t = e.value;
                    return DataRow(
                      color: WidgetStateProperty.all(e.key.isEven ? Colors.white : ReportColors.maroonLight),
                      cells: [
                        DataCell(Text(t.receiptNo)),
                        DataCell(Text(t.date)),
                        DataCell(Text(t.time)),
                        DataCell(Text(t.studentName)),
                        DataCell(Text(t.feeType)),
                        DataCell(Text(t.mode)),
                        DataCell(Text(inr(t.amount))),
                        DataCell(Text(t.status)),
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
          const Icon(Icons.calendar_today, size: 64, color: ReportColors.maroon),
          const SizedBox(height: 16),
          Text(message, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ReportColors.maroon)),
          const Text('No transactions match the selected filters.', style: TextStyle(color: ReportColors.greyText)),
        ],
      ),
    );
  }

  Future<void> _confirmExportPdf(BuildContext context, DateWiseTransactionReport r) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Export PDF'),
        content: Text('Download "Date-wise Transaction Report" as PDF for period ${_fromDate ?? 'All'} to ${_toDate ?? 'All'}?'),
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

  Future<void> _exportPdf(BuildContext context, DateWiseTransactionReport r) async {
    final collegeName = ref.read(authProvider).user?.collegeName ?? 'MIT College';
    final rows = r.rows.asMap().entries.map((e) {
      final t = e.value;
      return [
        t.receiptNo,
        t.date,
        t.time,
        t.studentName,
        t.feeType,
        t.mode,
        inr(t.amount),
        t.status,
      ];
    }).toList();

    await exportReportPdf(
      filename: 'date_wise_transactions',
      title: 'Date-wise Transaction Report',
      subtitle: '${_groupBy.toUpperCase()} wise | From ${_fromDate ?? 'All'} To ${_toDate ?? 'All'}',
      headers: ['Receipt No', 'Date', 'Time', 'Student', 'Fee Type', 'Mode', 'Amount', 'Status'],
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
