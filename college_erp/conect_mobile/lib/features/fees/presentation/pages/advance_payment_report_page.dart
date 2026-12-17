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

class AdvancePaymentReportPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const AdvancePaymentReportPage({super.key, this.collegeId});

  @override
  ConsumerState<AdvancePaymentReportPage> createState() => _AdvancePaymentReportPageState();
}

class _AdvancePaymentReportPageState extends ConsumerState<AdvancePaymentReportPage>
    with AutoRefreshOnResume<AdvancePaymentReportPage> {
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
    ref.invalidate(advancePaymentReportProvider(_buildFilters()));
  }

  String get _college =>
      widget.collegeId ?? ref.read(authProvider).user?.collegeId ?? '';

  ({String collegeId, String? academicYear, String? department, String? course, int? semester, String? feeType, String? fromDate, String? toDate, String? status, int? page, int? limit, String? sortBy, String? sortOrder}) _buildFilters() => (
    collegeId: _college,
    academicYear: '',
    department: _department,
    course: _course,
    semester: _semester,
    feeType: null,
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
        _department = result['department'];
        _course = result['course'];
        _semester = result['semester'] is int ? result['semester'] : (result['semester'] == null ? null : int.tryParse(result['semester'].toString()));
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

  @override
  Widget build(BuildContext context) {
    final academicYear = ref.watch(feesAcademicYearProvider);
    final filters = (
      collegeId: _college,
      academicYear: academicYear,
      department: null,
      course: null,
      semester: null,
      feeType: null,
      fromDate: null,
      toDate: null,
      status: null,
      page: _page,
      limit: _limit,
      sortBy: null,
      sortOrder: null,
    );
    final reportAsync = ref.watch(advancePaymentReportProvider(filters));
    return Scaffold(
      backgroundColor: _C.background,
      appBar: AppBar(
        backgroundColor: _C.primary,
        foregroundColor: Colors.white,
        title: const Text('Advance Payment Report', style: TextStyle(fontWeight: FontWeight.bold)),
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
          loading: () => const Center(
              child: CircularProgressIndicator(color: _C.primary)),
          error: (e, _) => _empty(
              icon: Icons.error_outline_rounded,
              title: 'Could not load',
              subtitle: e.toString().replaceFirst('Exception: ', ''),
              onRetry: () => ref.invalidate(advancePaymentReportProvider(filters))),
          data: (report) => Column(
              children: [
                _header(),
                _summaryCards(report),
                Expanded(child: _rowsList(report)),
                _exportRow(report),
              ],
            ),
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
        boxShadow: [
          BoxShadow(
            color: _C.primary.withValues(alpha: 0.28),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          ),
          const SizedBox(width: 4),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Advance Payment Report',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900)),
                SizedBox(height: 3),
                Text('Excess / Advance Payments & Carry Forward',
                    style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.trending_up_rounded,
                color: Colors.white, size: 24),
          ),
        ],
      ),
    );
  }

  Widget _summaryCards(AdvancePaymentReport report) {
    final s = report.summary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        children: [
          Row(
            children: [
              _summaryCard('Students', '${s.totalStudents}', _C.primary,
                  Icons.people_rounded),
              const SizedBox(width: 12),
              _summaryCard('Total Due', _money(s.totalDue), _C.warning,
                  Icons.attach_money_rounded),
              const SizedBox(width: 12),
              _summaryCard('Total Paid', _money(s.totalPaid), _C.success,
                  Icons.check_circle_rounded),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _summaryCard('Advance/Excess', _money(s.totalAdvance), _C.primary,
                  Icons.trending_up_rounded),
              const SizedBox(width: 12),
              _summaryCard('Carried Forward', _money(s.totalCarriedForward),
                  _C.warning, Icons.arrow_forward_rounded),
              const SizedBox(width: 12),
              _summaryCard('Refund Pending', _money(s.totalRefundPending),
                  _C.danger, Icons.pending_rounded),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _summaryCard('Refunded', _money(s.totalRefunded), _C.success,
                  Icons.money_off_rounded),
              const SizedBox(width: 12),
              _summaryCard(
                  'Outstanding',
                  _money(s.totalDue - s.totalPaid + s.totalAdvance),
                  _C.danger,
                  Icons.warning_rounded),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summaryCard(String label, String value, Color color, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _C.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _C.border),
          boxShadow: [
            BoxShadow(
              color: _C.primary.withValues(alpha: 0.04),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 17),
            ),
            const SizedBox(height: 10),
            Text(value,
                style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    color: _C.textPrimary)),
            const SizedBox(height: 2),
            Text(label,
                style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: _C.textMuted)),
          ],
        ),
      ),
    );
  }

  Widget _rowsList(AdvancePaymentReport report) {
    if (report.rows.isEmpty) {
      return _empty(
          icon: Icons.trending_up_rounded,
          title: 'No advance data',
          subtitle:
              'No advance/excess payment records for the selected filters.');
    }
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(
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
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                 Row(
                   children: [
                     Expanded(
                         child: Text(r.name,
                             style: const TextStyle(
                                 fontSize: 14,
                                 fontWeight: FontWeight.w800,
                                 color: _C.textPrimary),
                             overflow: TextOverflow.ellipsis)),
                     Text(_money(r.advanceExcess),
                         style: TextStyle(
                             fontSize: 14,
                             fontWeight: FontWeight.w900,
                             color: r.advanceExcess > 0
                                 ? _C.primary
                                 : _C.textMuted)),
                   ],
                 ),
                 const SizedBox(height: 4),
                 Wrap(
                   spacing: 8,
                   runSpacing: 4,
                   children: [
                     _chip(r.admissionNo ?? r.studentId, _C.textMuted),
                     _chip(r.department, _C.primary),
                     _chip(r.course, _C.warning),
                     _chip('Sem ${r.semester}', _C.textMuted),
                   ],
                 ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _metric('Fee Due', _money(r.feeDue), _C.textPrimary),
                    const SizedBox(width: 16),
                    _metric('Paid', _money(r.amountPaid), _C.success),
                    const SizedBox(width: 16),
                    _metric('Advance', _money(r.advanceExcess),
                        r.advanceExcess > 0 ? _C.primary : _C.textMuted),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _metric('Carried Forward', _money(r.carriedForward),
                        _C.warning),
                    const SizedBox(width: 16),
                    _metric('Refund Pending', _money(r.refundPending), _C.danger),
                    const SizedBox(width: 16),
                    _metric('Balance Due', _money(r.balance),
                        r.balance > 0 ? _C.danger : _C.success),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _metric(String label, String value, Color color) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: _C.textMuted)),
          const SizedBox(height: 2),
          Text(value,
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w800, color: color)),
        ],
      ),
    );
  }

  Widget _chip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 10.5, fontWeight: FontWeight.w700, color: color)),
    );
  }

  Widget _exportRow(AdvancePaymentReport report) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Row(
        children: [
          Expanded(
            child: _exportButton(
                'Export PDF', Icons.table_view_rounded, () => _confirmExportPdf(context, report)),
          ),
        ],
      ),
    );
  }

  Widget _exportButton(String label, IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: _C.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _C.primary.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: _C.primary, size: 19),
            const SizedBox(width: 8),
            Text(label,
                style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: _C.primary)),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmExportPdf(BuildContext context, AdvancePaymentReport report) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Export PDF'),
        content: Text('Download "Advance Payment Report" as PDF?'),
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

  Future<void> _exportPdf(AdvancePaymentReport report) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await exportFeesReportPdf(
        filename: 'advance_payment_report',
        title: 'Advance Payment Report',
        subtitle: 'Excess / Advance Payments & Carry Forward',
        headers: ['Student ID', 'Name', 'Department', 'Course', 'Academic Year', 'Semester', 'Fee Type', 'Fee Due', 'Amount Paid', 'Advance/Excess', 'Carried Forward', 'Refunded', 'Refund Pending', 'Balance', 'Status'],
        rows: [for (final r in report.rows) [r.admissionNo ?? r.studentId, r.name, r.department, r.course, r.academicYear, r.semester.toString(), r.feeType, r.feeDue.round().toString(), r.amountPaid.round().toString(), r.advanceExcess.round().toString(), r.carriedForward.round().toString(), r.refunded.round().toString(), r.refundPending.round().toString(), r.balance.round().toString(), r.status]],
      );
      messenger.showSnackBar(const SnackBar(content: Text('Advance payment report exported as PDF')));
    } catch (e) { messenger.showSnackBar(SnackBar(content: Text('Export failed: $e'))); }
  }

  Widget _empty(
      {required IconData icon,
      required String title,
      required String subtitle,
      VoidCallback? onRetry}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: _C.primary, size: 48),
            const SizedBox(height: 14),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: _C.textPrimary)),
            const SizedBox(height: 6),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: _C.textMuted)),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onRetry,
                style: FilledButton.styleFrom(backgroundColor: _C.primary),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Retry'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
