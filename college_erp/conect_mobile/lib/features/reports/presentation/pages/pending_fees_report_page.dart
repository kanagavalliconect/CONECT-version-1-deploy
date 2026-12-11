import 'package:flutter/material.dart';
import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../fees/presentation/fees_providers.dart';
import '../widgets/report_shared_widgets.dart';
import '../../data/report_pdf_export.dart';

class PendingFeesReportPage extends ConsumerStatefulWidget {
  const PendingFeesReportPage({super.key});

  @override
  ConsumerState<PendingFeesReportPage> createState() => _PendingFeesReportPageState();
}

class _PendingFeesReportPageState extends ConsumerState<PendingFeesReportPage> {
  String? _academicYear;
  String? _department;
  String? _course;
  int? _semester;
  String? _feeType;
  int _page = 1;
  int _limit = 50;

  @override
  Widget build(BuildContext context) {
    final collegeId = ref.watch(authProvider).user?.collegeId ?? '';
    final reportAsync = ref.watch(pendingFeesReportProvider((
      collegeId: collegeId,
      academicYear: _academicYear,
      department: _department,
      course: _course,
      semester: _semester,
      feeType: _feeType,
      fromDate: null,
      toDate: null,
      status: null,
      page: _page,
      limit: _limit,
      sortBy: 'paidAt',
      sortOrder: 'desc',
    )));

    return Scaffold(
      backgroundColor: ReportColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: const Text('Pending Fees Report', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: () => reportAsync.whenData((r) => _exportPdf(context, r)),
          ),
          IconButton(icon: const Icon(Icons.refresh), onPressed: () => ref.invalidate(pendingFeesReportProvider)),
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
                onPressed: () => ref.invalidate(pendingFeesReportProvider),
                child: const Text('Retry'),
              )
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, PendingFeesReport r) {
    final rows = r.rows;
    final collegeName = ref.watch(authProvider).user?.collegeName ?? 'MIT College';
    final summary = r.summary;
    final totalPending = summary.totalOutstanding;

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(pendingFeesReportProvider),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ReportHeader(
              reportTitle: 'Pending Fees Report',
              subtitle: 'Academic Year: ${_academicYear ?? 'All'} | As on ${DateTime.now().toString().split('T')[0]}',
              collegeName: collegeName,
            ),
            const SizedBox(height: 12),
            if (rows.isEmpty)
              _emptyState('No pending fee records found')
            else ...[
              SummaryCardsRow(cards: [
                SummaryCardData(label: 'Students with Pending Fees', value: '${summary.totalStudents}'),
                SummaryCardData(label: 'Total Pending Amount', value: inr(totalPending), valueColor: ReportColors.danger),
                SummaryCardData(label: 'Overdue Students', value: '${summary.overdueCount}', valueColor: ReportColors.danger),
                SummaryCardData(label: 'Overdue Amount', value: inr(summary.overdueAmount), valueColor: ReportColors.danger),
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
                    DataColumn(label: Text('Department/Course')),
                    DataColumn(label: Text('Semester')),
                    DataColumn(label: Text('Academic Year')),
                    DataColumn(label: Text('Fee Type')),
                    DataColumn(label: Text('Total Fee'), numeric: true),
                    DataColumn(label: Text('Paid'), numeric: true),
                    DataColumn(label: Text('Outstanding'), numeric: true),
                    DataColumn(label: Text('Due Date')),
                    DataColumn(label: Text('Status')),
                  ],
                  rows: rows.asMap().entries.map((e) {
                    final row = e.value;
                    final days = row.overdueDays;
                    final statusColor = days > 60 ? ReportColors.danger : (days > 0 ? ReportColors.warning : ReportColors.success);
                    final statusText = days > 0 ? 'Overdue ${days}d' : 'Upcoming';
                    return DataRow(
                      color: WidgetStateProperty.all(e.key.isEven ? Colors.white : ReportColors.maroonLight),
                      cells: [
                        DataCell(Text('${e.key + 1}')),
                        DataCell(Text(row.rollNumber)),
                        DataCell(Text(row.name)),
                        DataCell(Text('${row.department}/${row.course}')),
                        DataCell(Text('${row.semester}')),
                        DataCell(Text(row.academicYear)),
                        DataCell(Text(row.feeType)),
                        DataCell(Text(inr(row.totalFee))),
                        DataCell(Text(inr(row.paid))),
                        DataCell(Text(inr(row.outstanding), style: const TextStyle(fontWeight: FontWeight.bold))),
                        DataCell(Text(row.dueDate.split('T')[0])),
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
          const Icon(Icons.pending_actions, size: 64, color: ReportColors.maroon),
          const SizedBox(height: 16),
          Text(message, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ReportColors.maroon)),
          const Text('No pending fee records match the selected filters.', style: TextStyle(color: ReportColors.greyText)),
        ],
      ),
    );
  }

  Future<void> _exportPdf(BuildContext context, PendingFeesReport r) async {
    final collegeName = ref.read(authProvider).user?.collegeName ?? 'MIT College';
    final rows = r.rows.asMap().entries.map((e) {
      final row = e.value;
      return [
        '${e.key + 1}',
        row.rollNumber,
        row.name,
        '${row.department}/${row.course}',
        '${row.semester}',
        row.academicYear,
        row.feeType,
        inr(row.totalFee),
        inr(row.paid),
        inr(row.outstanding),
        row.dueDate.split('T')[0],
        row.isOverdue ? 'Overdue' : 'Upcoming',
      ];
    }).toList();

    await exportReportPdf(
      filename: 'pending_fees_report',
      title: 'Pending Fees Report',
      subtitle: 'Academic Year: ${_academicYear ?? 'All'} | As on ${DateTime.now().toString().split('T')[0]}',
      headers: ['S.No', 'Roll No', 'Student Name', 'Department/Course', 'Semester', 'Academic Year', 'Fee Type', 'Total Fee', 'Paid', 'Outstanding', 'Due Date', 'Status'],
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
