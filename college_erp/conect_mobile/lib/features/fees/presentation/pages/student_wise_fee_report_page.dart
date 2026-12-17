import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../../core/navigation/auto_refresh.dart';
import '../../../reports/presentation/widgets/report_filter_popup.dart';
import '../../data/fees_pdf_export.dart';
import '../../data/fees_models.dart';
import '../fees_providers.dart';

class _C {
  static const Color primary = AppColors.primary;
  static const Color primaryDark = AppColors.secondary;
  static const Color primaryLight = AppColors.surfaceAlt;
  static const Color background = Color(0xFFFAF9FC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color success = Color(0xFF16834A);
  static const Color warning = Color(0xFFF59E0B);
  static const Color danger = Color(0xFFE74C3C);
  static const Color textPrimary = Color(0xFF1F1420);
  static const Color textMuted = Color(0xFF6B6472);
  static const Color border = Color(0xFFECE7EE);
  static const LinearGradient gradient = LinearGradient(
    colors: [primary, primaryDark],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

class StudentWiseFeeReportPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const StudentWiseFeeReportPage({super.key, this.collegeId});

  @override
  ConsumerState<StudentWiseFeeReportPage> createState() => _StudentWiseFeeReportPageState();
}

class _StudentWiseFeeReportPageState extends ConsumerState<StudentWiseFeeReportPage>
    with AutoRefreshOnResume<StudentWiseFeeReportPage> {
  String _feeTypeFilter = 'All';
  int _page = 1;
  final int _limit = 50;

  // Real-data filter popup state
  String? _department;
  String? _course;
  int? _semester;
  String? _fromDate;
  String? _toDate;
  String? _student;
  String? _status;
  String _groupBy = 'date';

  @override
  void refreshOnResume() {
    ref.invalidate(studentWiseFeeReportProvider(_buildFilters()));
  }

  String get _college =>
      widget.collegeId ?? ref.read(authProvider).user?.collegeId ?? '';

  ({String collegeId, String? academicYear, String? department, String? course, int? semester, String? feeType, String? fromDate, String? toDate, String? status, int? page, int? limit, String? sortBy, String? sortOrder}) _buildFilters() => (
    collegeId: _college,
    academicYear: ref.read(feesAcademicYearProvider),
    department: _department,
    course: _course,
    semester: _semester,
    feeType: _feeTypeFilter == 'All' ? null : _feeTypeFilter,
    fromDate: _fromDate,
    toDate: _toDate,
    status: _status,
    page: _page,
    limit: _limit,
    sortBy: null,
    sortOrder: null,
  );

  Future<void> _openFilterPopup() async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => ReportFilterPopup(
        collegeId: _college,
        initial: (
          academicYear: ref.read(feesAcademicYearProvider),
          department: _department,
          course: _course,
          semester: _semester,
          feeType: _feeTypeFilter == 'All' ? null : _feeTypeFilter,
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
        _department = result['department'];
        _course = result['course'];
        _semester = result['semester'] is int ? result['semester'] : (result['semester'] == null ? null : int.tryParse(result['semester'].toString()));
        _feeTypeFilter = result['feeType'] == null ? 'All' : result['feeType'];
        _fromDate = result['fromDate'];
        _toDate = result['toDate'];
        _student = result['student'];
        _status = result['status'];
        _groupBy = result['groupBy'] ?? 'date';
        _page = 1;
      });
    }
  }

  String _money(double v) {
    if (v >= 100000) return '₹${(v / 100000).toStringAsFixed(2)} L';
    final digits = v.round().toString();
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
      buf.write(digits[i]);
    }
    return '₹$buf';
  }

  String _statusColor(String status) {
    switch (status) {
      case 'PAID':
        return '#16834A';
      case 'PARTIAL':
        return '#F59E0B';
      case 'OVERDUE':
        return '#E74C3C';
      default:
        return '#6B6472';
    }
  }

  @override
  Widget build(BuildContext context) {
    final reportAsync = ref.watch(studentWiseFeeReportProvider(_buildFilters()));

    return Scaffold(
      backgroundColor: _C.background,
      appBar: AppBar(
        backgroundColor: _C.primary,
        foregroundColor: Colors.white,
        title: const Text('Student-wise Fee Report', style: TextStyle(fontWeight: FontWeight.bold)),
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
        ),
        actions: [
          IconButton(icon: const Icon(Icons.filter_list_rounded), onPressed: _openFilterPopup, tooltip: 'Filters'),
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: () => reportAsync.whenData((r) => _confirmExportPdf(context, r)),
          ),
        ],
      ),
      body: SafeArea(
        child: reportAsync.when(
          loading: () => const Center(child: CircularProgressIndicator(color: _C.primary)),
          error: (e, _) => _empty(icon: Icons.error_outline_rounded, title: 'Could not load', subtitle: e.toString().replaceFirst('Exception: ', ''), onRetry: () => ref.invalidate(studentWiseFeeReportProvider(_buildFilters()))),
          data: (report) => Column(children: [
            _header(),
            _filterRow(report),
            _summaryCards(report),
            Expanded(child: _rowsList(report)),
            _exportRow(report),
          ]),
        ),
      ),
    );
  }

  Widget _header() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(8, 10, 16, 18),
      decoration: BoxDecoration(
        gradient: _C.gradient,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
        boxShadow: [BoxShadow(color: _C.primary.withValues(alpha: 0.28), blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: Row(children: [
        const SizedBox(width: 4),
        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Student-wise Fee Report', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)), SizedBox(height: 3), Text('Per-Student Fee Breakdown & Status', style: TextStyle(color: Colors.white70, fontSize: 12.5, fontWeight: FontWeight.w600))])),
        Container(width: 44, height: 44, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), shape: BoxShape.circle), child: const Icon(Icons.people_rounded, color: Colors.white, size: 24)),
      ]),
    );
  }

  Widget _filterRow(StudentWiseFeeReport report) {
    return Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 8), child: Row(children: [
      Expanded(child: DropdownButtonFormField<String>(value: _feeTypeFilter, decoration: InputDecoration(labelText: 'Fee Type', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8)), items: ['All', 'TUITION', 'HOSTEL', 'LIBRARY', 'EXAM', 'TRANSPORT', 'OTHER'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(), onChanged: (v) => setState(() { _feeTypeFilter = v!; _page = 1; }))),
    ]));
  }

  Widget _summaryCards(StudentWiseFeeReport report) {
    final s = report.summary;
    return Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: Column(children: [
      Row(children: [_summaryCard('Total Students', '${s.totalStudents}', _C.primary, Icons.people_rounded), const SizedBox(width: 12), _summaryCard('Total Demand', _money(s.totalDemand), _C.warning, Icons.attach_money_rounded)]),
      const SizedBox(height: 12),
      Row(children: [_summaryCard('Total Paid', _money(s.totalPaid), _C.success, Icons.check_circle_rounded), const SizedBox(width: 12), _summaryCard('Total Balance', _money(s.totalBalance), _C.danger, Icons.pending_rounded)]),
    ]));
  }

  Widget _summaryCard(String label, String value, Color color, IconData icon) {
    return Expanded(child: Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: _C.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: _C.border), boxShadow: [BoxShadow(color: _C.primary.withValues(alpha: 0.04), blurRadius: 12, offset: const Offset(0, 6))]), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(width: 34, height: 34, decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)), child: Icon(icon, color: color, size: 17)),
      const SizedBox(height: 10), Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: _C.textPrimary)),
      const SizedBox(height: 2), Text(label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: _C.textMuted))])));
  }

  Widget _rowsList(StudentWiseFeeReport report) {
    if (report.rows.isEmpty) return _empty(icon: Icons.people_rounded, title: 'No fee data', subtitle: 'No student fee records for the selected filters.');
    return ListView.builder(
      padding:         EdgeInsets.fromLTRB(
          16, 0, 16, 16 + MediaQuery.of(context).padding.bottom,
        ),
      itemCount: report.rows.length,
      itemBuilder: (_, i) {
        final r = report.rows[i];
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          elevation: 0,
          color: _C.surface,
          child: ExpansionTile(
            leading: CircleAvatar(
              backgroundColor: _C.primaryLight,
              child: Text(
                r.name.isNotEmpty ? r.name[0] : '?',
                style: const TextStyle(color: _C.primary, fontWeight: FontWeight.bold),
              ),
            ),
            title: Text(r.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: _C.textPrimary), overflow: TextOverflow.ellipsis),
            subtitle: Text('${r.rollNumber} · ${r.department} · ${r.course} Sem ${r.semester}', style: const TextStyle(fontSize: 11, color: _C.textMuted), overflow: TextOverflow.ellipsis, maxLines: 1),
            trailing: SizedBox(
              width: 80,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _statusColor(r.status) == '#16834A'
                      ? _C.success.withValues(alpha: 0.12)
                      : _statusColor(r.status) == '#F59E0B'
                          ? _C.warning.withValues(alpha: 0.12)
                          : _C.danger.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  r.status,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: _statusColor(r.status) == '#16834A'
                        ? _C.success
                        : _statusColor(r.status) == '#F59E0B'
                            ? _C.warning
                            : _C.danger,
                  ),
                ),
              ),
            ),
            children: [
              Padding(
                padding:         EdgeInsets.fromLTRB(
          16, 0, 16, 16 + MediaQuery.of(context).padding.bottom,
        ),
                child: Column(
                  children: [
                    ...r.fees.map((f) {
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        color: _C.surface,
                        child: ListTile(
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundColor: _C.primaryLight,
                            child: Icon(_feeIcon(f.feeType), size: 16, color: _C.primary),
                          ),
                          title: Text(f.feeType, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: _C.textPrimary)),
                          subtitle: Text('Due: ${_formatDate(f.dueDate)} · Status: ${f.status}', style: const TextStyle(fontSize: 11, color: _C.textMuted)),
                           trailing: SizedBox(
                             width: 90,
                             child: Column(
                               mainAxisAlignment: MainAxisAlignment.center,
                               crossAxisAlignment: CrossAxisAlignment.end,
                               children: [
                                 Text(_money(f.total), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: _C.textPrimary)),
                                 Text('Paid: ${_money(f.paid)}', style: const TextStyle(fontSize: 11, color: _C.success)),
                                 Text('Bal: ${_money(f.balance)}', style: TextStyle(fontSize: 11, color: f.balance > 0 ? _C.danger : _C.success)),
                               ],
                             ),
                           ),
                        ),
                      );
                    }),
                    const Divider(),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Total', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: _C.textPrimary)), Text(_money(r.totalDemand), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: _C.textPrimary))]),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Paid', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: _C.textMuted)), Text(_money(r.totalPaid), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: _C.success))]),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Balance', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: _C.danger)), Text(_money(r.totalBalance), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: _C.danger))]),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  IconData _feeIcon(String type) => switch (type) { 'TUITION' => Icons.school_rounded, 'HOSTEL' => Icons.bed_rounded, 'LIBRARY' => Icons.library_books_rounded, 'EXAM' => Icons.assignment_rounded, 'TRANSPORT' => Icons.directions_bus_rounded, _ => Icons.receipt_rounded };

  String _formatDate(String d) => d.split('T')[0];

  Widget _chip(String label, Color color) {
    return Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)), child: Text(label, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: color)));
  }

  Widget _exportRow(StudentWiseFeeReport report) {
    return Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 16), child: Row(children: [Expanded(child: _exportButton('Export PDF', Icons.table_view_rounded, () => _confirmExportPdf(context, report)))]));
  }

  Widget _exportButton(String label, IconData icon, VoidCallback onTap) {
    return InkWell(onTap: onTap, borderRadius: BorderRadius.circular(14), child: Container(padding: const EdgeInsets.symmetric(vertical: 14), decoration: BoxDecoration(color: _C.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: _C.primary.withValues(alpha: 0.3))), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(icon, color: _C.primary, size: 19), const SizedBox(width: 8), Text(label, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: _C.primary))])));
  }

  Future<void> _confirmExportPdf(BuildContext context, StudentWiseFeeReport report) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Export PDF'),
        content: Text('Download "Student-wise Fee Report" as PDF?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: _C.primary),
            child: const Text('Download'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      _exportPdf(report);
    }
  }

  Future<void> _exportPdf(StudentWiseFeeReport report) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await exportFeesReportPdf(
        filename: 'student_wise_fee_report',
        title: 'Student-wise Fee Report',
        subtitle: 'Per-Student Fee Breakdown & Status',
        headers: ['Student ID', 'Roll No', 'Name', 'Department', 'Course', 'Academic Year', 'Semester', 'Fee Type', 'Total', 'Paid', 'Balance', 'Due Date', 'Status'],
        rows: [for (final r in report.rows) for (final f in r.fees) [r.rollNumber, r.rollNumber, r.name, r.department, r.course, r.academicYear, r.semester.toString(), f.feeType, f.total.round().toString(), f.paid.round().toString(), f.balance.round().toString(), _formatDate(f.dueDate), f.status]],
      );
      messenger.showSnackBar(const SnackBar(content: Text('Student-wise fee report exported as PDF')));
    } catch (e) { messenger.showSnackBar(SnackBar(content: Text('Export failed: $e'))); }
  }

  Widget _empty({required IconData icon, required String title, required String subtitle, VoidCallback? onRetry}) {
    return Center(child: Padding(padding: const EdgeInsets.all(32), child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, color: _C.primary, size: 48), const SizedBox(height: 14),
      Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _C.textPrimary)),
      const SizedBox(height: 6), Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: _C.textMuted)),
      if (onRetry != null) ...[const SizedBox(height: 16), FilledButton.icon(onPressed: onRetry, style: FilledButton.styleFrom(backgroundColor: _C.primary), icon: const Icon(Icons.refresh_rounded, size: 18), label: const Text('Retry'))],
    ])));
  }
}
