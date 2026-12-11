import 'package:flutter/material.dart';
import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../fees/presentation/fees_providers.dart';
import '../widgets/report_shared_widgets.dart';
import '../../data/report_pdf_export.dart';

const _feeTypes = ['All', 'TUITION', 'HOSTEL', 'LIBRARY', 'EXAM', 'TRANSPORT', 'OTHER'];

class IndividualStudentFeeStatementPage extends ConsumerStatefulWidget {
  const IndividualStudentFeeStatementPage({super.key});

  @override
  ConsumerState<IndividualStudentFeeStatementPage> createState() => _IndividualStudentFeeStatementPageState();
}

class _IndividualStudentFeeStatementPageState extends ConsumerState<IndividualStudentFeeStatementPage> {
  String? _department;
  String? _course;
  int? _semester;
  String? _academicYear;
  String? _feeType;
  String? _studentSearch;

  Widget _buildFilter(BuildContext context, AsyncValue<FeesFilters> filters) {
    final deptItems = ['All', ...filters.valueOrNull?.departments ?? []];
    final courseItems = ['All', ...filters.valueOrNull?.courses ?? []];
    final semesterItems = ['All', ...(filters.valueOrNull?.semesters.map((s) => s.label.toString()) ?? [])];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Filter Students', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: ReportColors.maroon)),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            SizedBox(
              width: _filterWidth(context),
              child: DropdownButtonFormField<String>(
                value: _department,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Department', border: OutlineInputBorder(), filled: true, fillColor: ReportColors.background),
                items: deptItems.map((d) => DropdownMenuItem(value: d == 'All' ? null : d, child: Text(d == 'All' ? 'All Departments' : d))).toList(),
                onChanged: (v) => setState(() => _department = v),
              ),
            ),
            SizedBox(
              width: _filterWidth(context),
              child: DropdownButtonFormField<String>(
                value: _course,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Course', border: OutlineInputBorder(), filled: true, fillColor: ReportColors.background),
                items: courseItems.map((c) => DropdownMenuItem(value: c == 'All' ? null : c, child: Text(c == 'All' ? 'All Courses' : c))).toList(),
                onChanged: (v) => setState(() => _course = v),
              ),
            ),
            SizedBox(
              width: _filterWidth(context),
              child: DropdownButtonFormField<String>(
                value: _semester == null ? 'All' : _semester.toString(),
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Semester', border: OutlineInputBorder(), filled: true, fillColor: ReportColors.background),
                items: semesterItems.map((s) => DropdownMenuItem(value: s, child: Text(s == 'All' ? 'All Semesters' : 'Sem $s'))).toList(),
                onChanged: (v) => setState(() => _semester = v == null || v == 'All' ? null : int.tryParse(v)),
              ),
            ),
            SizedBox(
              width: _filterWidth(context),
              child: DropdownButtonFormField<String>(
                value: _academicYear,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Academic Year', border: OutlineInputBorder(), filled: true, fillColor: ReportColors.background),
                items: ['All', ...(filters.valueOrNull?.academicYears ?? [])].map((y) => DropdownMenuItem(value: y == 'All' ? null : y, child: Text(y == 'All' ? 'All Years' : y))).toList(),
                onChanged: (v) => setState(() => _academicYear = v),
              ),
            ),
            SizedBox(
              width: _filterWidth(context),
              child: DropdownButtonFormField<String>(
                value: _feeType,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Fee Type', border: OutlineInputBorder(), filled: true, fillColor: ReportColors.background),
                items: _feeTypes.map((ft) => DropdownMenuItem(value: ft == 'All' ? null : ft, child: Text(ft == 'All' ? 'All Fee Types' : ft))).toList(),
                onChanged: (v) => setState(() => _feeType = v),
              ),
            ),
            SizedBox(
              width: _filterWidth(context) * 1.5,
              child: TextField(
                decoration: const InputDecoration(labelText: 'Student (Roll No / Admission No / Name)', border: OutlineInputBorder(), filled: true, fillColor: ReportColors.background),
                onChanged: (v) => setState(() => _studentSearch = v.isEmpty ? null : v.trim()),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () => setState(() {
                _department = null;
                _course = null;
                _semester = null;
                _academicYear = null;
                _feeType = null;
                _studentSearch = null;
              }),
              icon: const Icon(Icons.clear_all, size: 18),
              label: const Text('Clear Filters'),
            ),
            const Spacer(),
            FilledButton.icon(
              onPressed: () => ref.invalidate(studentFeeStatementsProvider(_buildArgs())),
              style: FilledButton.styleFrom(backgroundColor: ReportColors.maroon),
              icon: const Icon(Icons.search_rounded, size: 18),
              label: const Text('Apply Filters', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ],
    );
  }

  double _filterWidth(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    if (width > 1024) return 220.0;
    if (width > 600) return 180.0;
    return 160.0;
  }

  ({String collegeId, String? rollNumber, String? admissionNo, String? name, String? student, String? academicYear, int? semester, String? feeType, String? department, String? course}) _buildArgs() => (
    collegeId: ref.read(authProvider).user?.collegeId ?? '',
    rollNumber: null,
    admissionNo: null,
    name: null,
    student: _studentSearch,
    academicYear: _academicYear,
    semester: _semester,
    feeType: _feeType,
    department: _department,
    course: _course,
  );

  @override
  Widget build(BuildContext context) {
    final collegeId = ref.watch(authProvider).user?.collegeId ?? '';
    final collegeName = ref.watch(authProvider).user?.collegeName ?? 'MIT College';
    final filtersAsync = ref.watch(feesFiltersProvider(collegeId));
    final args = _buildArgs();
    final stmtsAsync = ref.watch(studentFeeStatementsProvider(args));

    return Scaffold(
      backgroundColor: ReportColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: const Text('Student Fee Statement', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: () => stmtsAsync.whenData((r) => _exportPdf(context, r, collegeName)),
          ),
          IconButton(icon: const Icon(Icons.refresh), onPressed: () => ref.invalidate(studentFeeStatementsProvider(args))),
        ],
      ),
      body: filtersAsync.when(
        data: (filters) => stmtsAsync.when(
          data: (r) => _buildBody(context, r, filters, collegeName),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('Failed to load statements', style: TextStyle(color: Colors.red)),
                const SizedBox(height: 8),
                ElevatedButton(onPressed: () => ref.invalidate(studentFeeStatementsProvider(args)), child: const Text('Retry'))
              ],
            ),
          ),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Failed to load filter options: $e', style: const TextStyle(color: Colors.red))),
      ),
    );
  }

  Widget _buildBody(BuildContext context, StudentFeeStatementsResponse r, FeesFilters filters, String collegeName) {
    final students = r.students;
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(studentFeeStatementsProvider(_buildArgs())),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ReportHeader(
              reportTitle: 'Student Fee Statement',
              subtitle: r.totalStudents == 1
                  ? 'Student: ${students.first.student.name} | ${students.first.student.admissionNo}'
                  : '$totalLabel Students matched | As on ${DateTime.now().toString().split('T')[0]}',
              collegeName: collegeName,
            ),
            const SizedBox(height: 12),
            _buildFilter(context, AsyncValue.data(filters)),
            const SizedBox(height: 16),
            if (students.isEmpty)
              _emptyState('No students found matching the selected criteria.')
            else ...[
              SummaryCardsRow(cards: [
                SummaryCardData(label: 'Students', value: '${r.totalStudents}'),
                SummaryCardData(label: 'Total Demand', value: inr(r.summary.totalDemand), valueColor: ReportColors.maroon),
                SummaryCardData(label: 'Total Paid', value: inr(r.summary.totalPaid), valueColor: ReportColors.success),
                SummaryCardData(label: 'Balance Due', value: inr(r.summary.totalBalance), valueColor: ReportColors.danger),
              ]),
              const SizedBox(height: 16),
              ...students.map((s) => _studentCard(context, s)).toList(),
              const SignatureFooter(),
            ],
          ],
        ),
      ),
    );
  }

  String get totalLabel {
    final parts = <String>[];
    if (_department != null) parts.add('Dept: $_department');
    if (_course != null) parts.add('Course: $_course');
    if (_semester != null) parts.add('Sem: $_semester');
    if (_academicYear != null) parts.add('Year: $_academicYear');
    return parts.isNotEmpty ? parts.join(' • ') : 'Students';
  }

  Widget _studentCard(BuildContext context, IndividualStudentFeeStatement s) {
    final student = s.student;
    final breakdown = s.breakdown;
    final summary = s.summary;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: ReportColors.background, borderRadius: BorderRadius.circular(12), border: Border.all(color: ReportColors.border)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(radius: 22, backgroundColor: ReportColors.maroonLight, child: Text(student.name.isNotEmpty ? student.name[0] : '?', style: const TextStyle(color: ReportColors.maroon, fontWeight: FontWeight.bold))),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(student.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: ReportColors.maroon)),
                    Text('${student.admissionNo} • ${student.department}/${student.course} • Sem ${student.semester}', style: const TextStyle(fontSize: 12, color: ReportColors.greyText)),
                    if (student.rollNumber.isNotEmpty) Text('Roll: ${student.rollNumber}', style: const TextStyle(fontSize: 11, color: ReportColors.greyText)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(inr(summary.totalDemand), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: ReportColors.maroon)),
                  Text('Balance: ${inr(summary.totalBalance)}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: summary.totalBalance > 0 ? ReportColors.danger : ReportColors.success)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (breakdown.isEmpty)
            const Text('No fee records', style: TextStyle(color: ReportColors.greyText, fontSize: 12))
          else ...[
            const Text('Fee Breakdown', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: ReportColors.maroon)),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowColor: WidgetStateProperty.all(ReportColors.maroon),
                headingTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                columns: const [
                  DataColumn(label: Text('Fee Head', style: TextStyle(fontSize: 11))),
                  DataColumn(label: Text('Year', style: TextStyle(fontSize: 11))),
                  DataColumn(label: Text('Sem', style: TextStyle(fontSize: 11))),
                  DataColumn(label: Text('Type', style: TextStyle(fontSize: 11))),
                  DataColumn(label: Text('Demand', style: TextStyle(fontSize: 11)), numeric: true),
                  DataColumn(label: Text('Paid', style: TextStyle(fontSize: 11)), numeric: true),
                  DataColumn(label: Text('Balance', style: TextStyle(fontSize: 11)), numeric: true),
                  DataColumn(label: Text('Status', style: TextStyle(fontSize: 11))),
                ],
                rows: breakdown.map((f) {
                  return DataRow(
                    color: WidgetStateProperty.all(ReportColors.maroonLight),
                    cells: [
                      DataCell(Text(f.feeHeadName ?? f.feeType, style: const TextStyle(fontSize: 11))),
                      DataCell(Text(f.academicYear, style: const TextStyle(fontSize: 11))),
                      DataCell(Text(f.semester.toString(), style: const TextStyle(fontSize: 11))),
                      DataCell(Text(f.feeType, style: const TextStyle(fontSize: 11))),
                      DataCell(Text(inr(f.demand), style: const TextStyle(fontSize: 11))),
                      DataCell(Text(inr(f.paid), style: const TextStyle(fontSize: 11))),
                      DataCell(Text(inr(f.balance), style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: f.balance > 0 ? ReportColors.danger : ReportColors.success))),
                      DataCell(Text(f.status, style: const TextStyle(fontSize: 10))),
                    ],
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Text('Total: ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                Text(inr(summary.totalDemand), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                const SizedBox(width: 12),
                Text('Paid: ${inr(summary.totalPaid)}', style: const TextStyle(fontSize: 12, color: ReportColors.success)),
                const SizedBox(width: 12),
                Text('Due: ${inr(summary.totalBalance)}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: summary.totalBalance > 0 ? ReportColors.danger : ReportColors.success)),
              ],
            ),
            if (summary.nextDueDate != null) ...[
              const SizedBox(height: 4),
              Text('Next Due: ${summary.nextDueDate}', style: const TextStyle(fontSize: 11, color: ReportColors.greyText)),
            ],
          ],
        ],
      ),
    );
  }

  Widget _emptyState(String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.receipt_outlined, size: 64, color: ReportColors.maroon),
          const SizedBox(height: 16),
          Text(message, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ReportColors.maroon)),
          const Text('Try adjusting the department, course, semester or academic year filters.', style: TextStyle(color: ReportColors.greyText)),
        ],
      ),
    );
  }

  Future<void> _exportPdf(BuildContext context, StudentFeeStatementsResponse r, String collegeName) async {
    final rows = <List<String>>[];
    var sno = 0;
    for (final s in r.students) {
      final student = s.student;
      for (final f in s.breakdown) {
        sno++;
        rows.add([
          '$sno',
          student.rollNumber,
          student.admissionNo,
          student.name,
          student.department,
          student.course,
          student.semester.toString(),
          f.academicYear,
          f.feeType,
          f.feeHeadName ?? f.feeType,
          inr(f.demand),
          inr(f.paid),
          inr(f.balance),
          f.status,
        ]);
      }
    }
    rows.add(['', '', '', '', '', '', '', '', '', 'Total', inr(r.summary.totalDemand), inr(r.summary.totalPaid), inr(r.summary.totalBalance), '']);

    final filterParts = <String>[];
    if (_department != null) filterParts.add('Dept: $_department');
    if (_course != null) filterParts.add('Course: $_course');
    if (_semester != null) filterParts.add('Sem: $_semester');
    if (_academicYear != null) filterParts.add('Year: $_academicYear');
    if (_feeType != null) filterParts.add('Type: $_feeType');

    final messenger = ScaffoldMessenger.of(context);
    await exportReportPdf(
      filename: 'student_fee_statements',
      title: 'Student Fee Statements',
      subtitle: 'Students: ${r.totalStudents} | ${filterParts.isEmpty ? 'All' : filterParts.join(', ')}',
      headers: ['S.No', 'Roll No', 'Admission No', 'Name', 'Department', 'Course', 'Sem', 'Year', 'Fee Type', 'Head', 'Demand', 'Paid', 'Balance', 'Status'],
      rows: rows,
      collegeName: collegeName,
      academicYear: _academicYear ?? '2026-27',
    );
    if (mounted) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Student fee statements PDF exported successfully')),
      );
    }
  }
}
