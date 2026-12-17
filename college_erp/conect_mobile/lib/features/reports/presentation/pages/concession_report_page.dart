import 'package:flutter/material.dart';
import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../fees/presentation/fees_providers.dart';
import '../widgets/report_shared_widgets.dart';
import '../widgets/report_filter_popup.dart';
import '../../data/report_pdf_export.dart';

class ConcessionReportPage extends ConsumerStatefulWidget {
  const ConcessionReportPage({super.key});

  @override
  ConsumerState<ConcessionReportPage> createState() => _ConcessionReportPageState();
}

class _ConcessionReportPageState extends ConsumerState<ConcessionReportPage> {
  String? _academicYear;
  String? _department;
  String? _course;
  int? _semester;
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
    feeType: null,
    fromDate: _fromDate,
    toDate: _toDate,
    status: _status,
    page: _page,
    limit: _limit,
    sortBy: 'createdAt',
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
          feeType: null,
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
    final reportAsync = ref.watch(concessionScholarshipReportProvider(args));

    return Scaffold(
      backgroundColor: ReportColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: const Text('Concession / Scholarship Report', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(icon: const Icon(Icons.filter_list_rounded), onPressed: _openFilterPopup, tooltip: 'Filters'),
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: () => reportAsync.whenData((r) => _confirmExportPdf(context, r)),
          ),
          IconButton(icon: const Icon(Icons.refresh), onPressed: () => ref.invalidate(concessionScholarshipReportProvider(args))),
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
                onPressed: () => ref.invalidate(concessionScholarshipReportProvider(args)),
                child: const Text('Retry'),
              )
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, ConcessionScholarshipReport r, String collegeName) {
    final rows = r.rows;

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(concessionScholarshipReportProvider(_buildFilters())),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ReportHeader(
              reportTitle: 'Concession / Scholarship Report',
              subtitle: '${_groupBy.toUpperCase()} wise | Year: ${_academicYear ?? 'All'} | Period: ${_fromDate ?? 'All'} to ${_toDate ?? 'All'}',
              collegeName: collegeName,
            ),
            const SizedBox(height: 12),
            if (rows.isEmpty)
              _emptyState('No concession/scholarship records found')
            else ...[
              SummaryCardsRow(cards: [
                SummaryCardData(label: 'Total Requests', value: '${rows.length}'),
                SummaryCardData(label: 'Approved', value: '${rows.where((r) => r.status == 'APPROVED').length}', valueColor: ReportColors.success),
                SummaryCardData(label: 'Total Concession', value: inr(r.totalConcession)),
                SummaryCardData(label: 'Pending', value: '${rows.where((r) => r.status == 'PENDING').length}', valueColor: ReportColors.warning),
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
                    DataColumn(label: Text('Department')),
                    DataColumn(label: Text('Course')),
                    DataColumn(label: Text('Sem')),
                    DataColumn(label: Text('Fee Type')),
                    DataColumn(label: Text('Total Fee')),
                    DataColumn(label: Text('Concession')),
                    DataColumn(label: Text('Net Payable')),
                    DataColumn(label: Text('Status')),
                  ],
                  rows: rows.asMap().entries.map((e) {
                    final row = e.value;
                    final statusColor = row.status == 'APPROVED' ? ReportColors.success : (row.status == 'REJECTED' ? ReportColors.danger : ReportColors.warning);
                    return DataRow(
                      color: WidgetStateProperty.all(e.key.isEven ? Colors.white : ReportColors.maroonLight),
                      cells: [
                        DataCell(Text('${e.key + 1}')),
                        DataCell(Text(row.name)),
                        DataCell(Text(row.department)),
                        DataCell(Text(row.course)),
                        DataCell(Text(row.semester.toString())),
                        DataCell(Text(row.feeType)),
                        DataCell(Text(inr(row.totalFee))),
                        DataCell(Text(inr(row.concessionAmount))),
                        DataCell(Text(inr(row.netPayable))),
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
          Icon(Icons.local_offer, size: 64, color: ReportColors.maroon),
          const SizedBox(height: 16),
          Text(message, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ReportColors.maroon)),
          const Text('No concession/scholarship records match the selected filters.', style: TextStyle(color: ReportColors.greyText)),
        ],
      ),
    );
  }

  Future<void> _confirmExportPdf(BuildContext context, ConcessionScholarshipReport r) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Export PDF'),
        content: Text('Download "Concession / Scholarship Report" as PDF for period ${_fromDate ?? 'All'} to ${_toDate ?? 'All'}?'),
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

  Future<void> _exportPdf(BuildContext context, ConcessionScholarshipReport r) async {
    final collegeName = ref.read(authProvider).user?.collegeName ?? 'MIT College';
    final rows = r.rows.asMap().entries.map((e) {
      final row = e.value;
      return [
        '${e.key + 1}',
        row.name,
        row.department,
        row.course,
        row.semester.toString(),
        row.feeType,
        inr(row.totalFee),
        inr(row.concessionAmount),
        inr(row.netPayable),
        row.status,
      ];
    }).toList();

    await exportReportPdf(
      filename: 'concession_scholarship_report',
      title: 'Concession / Scholarship Report',
      subtitle: '${_groupBy.toUpperCase()} wise | Year: ${_academicYear ?? 'All'} | From ${_fromDate ?? 'All'} To ${_toDate ?? 'All'}',
      headers: ['S.No', 'Student', 'Department', 'Course', 'Sem', 'Fee Type', 'Total Fee', 'Concession', 'Net Payable', 'Status'],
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
