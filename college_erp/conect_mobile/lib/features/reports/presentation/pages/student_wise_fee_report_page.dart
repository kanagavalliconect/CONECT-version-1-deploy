import 'package:flutter/material.dart';
import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../fees/presentation/fees_providers.dart';
import '../widgets/report_shared_widgets.dart';
import '../widgets/report_filter_popup.dart';
import '../../data/report_pdf_export.dart';

class StudentWiseFeeReportPage extends ConsumerStatefulWidget {
  const StudentWiseFeeReportPage({super.key});

  @override
  ConsumerState<StudentWiseFeeReportPage> createState() => _StudentWiseFeeReportPageState();
}

class _StudentWiseFeeReportPageState extends ConsumerState<StudentWiseFeeReportPage> {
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
    final reportAsync = ref.watch(studentWiseFeeReportProvider(args));

    return Scaffold(
      backgroundColor: ReportColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: const Text('Student-wise Fee Report', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(icon: const Icon(Icons.filter_list_rounded), onPressed: _openFilterPopup, tooltip: 'Filters'),
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: () => reportAsync.whenData((r) => _confirmExportPdf(context, r)),
          ),
          IconButton(icon: const Icon(Icons.refresh), onPressed: () => ref.invalidate(studentWiseFeeReportProvider(args))),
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
                onPressed: () => ref.invalidate(studentWiseFeeReportProvider(args)),
                child: const Text('Retry'),
              )
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, StudentWiseFeeReport r, String collegeName) {
    final rows = r.rows;
    final summary = r.summary;

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(studentWiseFeeReportProvider(_buildFilters())),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ReportHeader(
              reportTitle: 'Student-wise Fee Report',
              subtitle: '${_groupBy.toUpperCase()} wise | Year: ${_academicYear ?? 'All'} | Period: ${_fromDate ?? 'All'} to ${_toDate ?? 'All'}',
              collegeName: collegeName,
            ),
            const SizedBox(height: 12),
            if (rows.isEmpty)
              _emptyState('No student fee records found')
            else ...[
              SummaryCardsRow(cards: [
                SummaryCardData(label: 'Total Students', value: '${summary.totalStudents}'),
                SummaryCardData(label: 'Total Demand', value: inr(summary.totalDemand)),
                SummaryCardData(label: 'Total Paid', value: inr(summary.totalPaid), valueColor: ReportColors.success),
                SummaryCardData(label: 'Total Balance', value: inr(summary.totalBalance), valueColor: ReportColors.danger),
              ]),
              const SizedBox(height: 16),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowColor: WidgetStateProperty.all(ReportColors.maroon),
                  headingTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                  columns: const [
                    DataColumn(label: Text('S.No')),
                    DataColumn(label: Text('Roll No')),
                    DataColumn(label: Text('Student Name')),
                    DataColumn(label: Text('Department')),
                    DataColumn(label: Text('Course')),
                    DataColumn(label: Text('Sem')),
                    DataColumn(label: Text('Fee Type')),
                    DataColumn(label: Text('Total Fee')),
                    DataColumn(label: Text('Paid')),
                    DataColumn(label: Text('Balance')),
                    DataColumn(label: Text('Status')),
                  ],
                  rows: rows.asMap().entries.map((e) {
                    final row = e.value;
                    final balance = row.totalBalance;
                    final statusColor = balance > 0 ? ReportColors.danger : ReportColors.success;
                    final statusText = balance == 0 ? 'Paid' : 'Pending';
                    return DataRow(
                      color: WidgetStateProperty.all(e.key.isEven ? Colors.white : ReportColors.maroonLight),
                      cells: [
                        DataCell(Text('${e.key + 1}')),
                        DataCell(Text(row.rollNumber)),
                        DataCell(Text(row.name)),
                        DataCell(Text(row.department)),
                        DataCell(Text(row.course)),
                        DataCell(Text('${row.semester}')),
                        DataCell(Text(row.fees.isNotEmpty ? row.fees.first.feeType : '-')),
                        DataCell(Text(inr(row.totalDemand))),
                        DataCell(Text(inr(row.totalPaid))),
                        DataCell(Text(inr(balance), style: TextStyle(color: statusColor, fontWeight: FontWeight.bold))),
                        DataCell(StatusChip(label: statusText, color: statusColor)),
                      ],
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 16),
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
          const Icon(Icons.people_outline, size: 64, color: ReportColors.maroon),
          const SizedBox(height: 16),
          Text(message, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ReportColors.maroon)),
          const Text('No student fee records match the selected filters.', style: TextStyle(color: ReportColors.greyText)),
        ],
      ),
    );
  }

  Future<void> _confirmExportPdf(BuildContext context, StudentWiseFeeReport r) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Export PDF'),
        content: Text('Download "Student-wise Fee Report" as PDF for period ${_fromDate ?? 'All'} to ${_toDate ?? 'All'}?'),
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

  Future<void> _exportPdf(BuildContext context, StudentWiseFeeReport r) async {
    final collegeName = ref.read(authProvider).user?.collegeName ?? 'MIT College';
    final rows = r.rows.asMap().entries.map((e) {
      final row = e.value;
      return [
        '${e.key + 1}',
        row.rollNumber,
        row.name,
        row.department,
        row.course,
        '${row.semester}',
        row.fees.isNotEmpty ? row.fees.first.feeType : '-',
        inr(row.totalDemand),
        inr(row.totalPaid),
        inr(row.totalBalance),
        row.totalBalance == 0 ? 'Paid' : 'Pending',
      ];
    }).toList();

    await exportReportPdf(
      filename: 'student_wise_fee_report',
      title: 'Student-wise Fee Report',
      subtitle: '${_groupBy.toUpperCase()} wise | Year: ${_academicYear ?? 'All'} | From ${_fromDate ?? 'All'} To ${_toDate ?? 'All'}',
      headers: ['S.No', 'Roll No', 'Student Name', 'Department', 'Course', 'Sem', 'Fee Type', 'Total Fee', 'Paid', 'Balance', 'Status'],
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
