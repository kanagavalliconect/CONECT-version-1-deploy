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

class RefundReportPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const RefundReportPage({super.key, this.collegeId});

  @override
  ConsumerState<RefundReportPage> createState() => _RefundReportPageState();
}

class _RefundReportPageState extends ConsumerState<RefundReportPage>
    with AutoRefreshOnResume<RefundReportPage> {
  String _statusFilter = 'All';
  int _page = 1;
  final int _limit = 50;

  // Real-data filter popup state
  String? _department;
  String? _course;
  int? _semester;
  String? _fromDate;
  String? _toDate;
  String? _student;
  String _groupBy = 'date';

  @override
  void refreshOnResume() {
    ref.invalidate(refundReportProvider(_buildFilters()));
  }

  String get _college =>
      widget.collegeId ?? ref.read(authProvider).user?.collegeId ?? '';

  ({String collegeId, String? academicYear, String? department, String? course, int? semester, String? feeType, String? fromDate, String? toDate, String? status, int? page, int? limit, String? sortBy, String? sortOrder}) _buildFilters() => (
    collegeId: _college,
    academicYear: ref.read(feesAcademicYearProvider),
    department: _department,
    course: _course,
    semester: _semester,
    feeType: null,
    fromDate: _fromDate,
    toDate: _toDate,
    status: _statusFilter == 'All' ? null : _statusFilter,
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
          status: _statusFilter == 'All' ? null : _statusFilter,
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
        _statusFilter = result['status'] == null ? 'All' : result['status'];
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
    final reportAsync = ref.watch(refundReportProvider(_buildFilters()));
    return Scaffold(
      backgroundColor: _C.background,
      appBar: AppBar(
        backgroundColor: _C.primary,
        foregroundColor: Colors.white,
        title: const Text('Refund Report', style: TextStyle(fontWeight: FontWeight.bold)),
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
              onRetry: () => ref.invalidate(refundReportProvider(_buildFilters()))),
          data: (report) => Column(
              children: [
                _header(),
                _filterRow(report),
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
          const SizedBox(width: 4),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Refund Report',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900)),
                SizedBox(height: 3),
                Text('Refund Details & Net Refunded Summary',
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
            child: const Icon(Icons.money_off_rounded,
                color: Colors.white, size: 24),
          ),
        ],
      ),
    );
  }

  Widget _filterRow(RefundReport report) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: DropdownButtonFormField<String>(
              value: _statusFilter,
              decoration: InputDecoration(
                labelText: 'Status',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
              items: ['All', 'PENDING', 'APPROVED', 'REJECTED']
                  .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                  .toList(),
              onChanged: (v) => setState(() { _statusFilter = v!; _page = 1; }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryCards(RefundReport report) {
    final s = report.summary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        children: [
          Row(
            children: [
              _summaryCard('Gross Refund', _money(s.grossRefund), _C.warning,
                  Icons.money_off_rounded),
              const SizedBox(width: 12),
              _summaryCard('Total Deduction', _money(s.totalDeduction),
                  _C.textMuted, Icons.remove_circle_rounded),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _summaryCard('Net Refunded', _money(s.netRefunded), _C.success,
                  Icons.check_circle_rounded),
              const SizedBox(width: 12),
              _summaryCard('Refund Count', '${s.totalRefunds}', _C.primary,
                  Icons.receipt_long_rounded),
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

  Widget _rowsList(RefundReport report) {
    if (report.rows.isEmpty) {
      return _empty(
          icon: Icons.money_off_rounded,
          title: 'No refunds',
          subtitle: 'No refund records for the selected filters.');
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
                        child: Text(r.receiptNo.isEmpty ? 'N/A' : r.receiptNo,
                            style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: _C.textPrimary))),
                    Text(_money(r.netRefunded),
                        style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: _C.success)),
                  ],
                ),
                 const SizedBox(height: 4),
                 Wrap(
                   spacing: 8,
                   runSpacing: 4,
                   children: [
                     _chip(r.admissionNo ?? r.studentId, _C.textMuted),
                     _chip(r.feeType, _C.primary),
                     _chip(r.status,
                         r.status == 'APPROVED'
                             ? _C.success
                             : r.status == 'REJECTED'
                                 ? _C.danger
                                 : _C.warning),
                   ],
                 ),
                const SizedBox(height: 8),
                Text(r.studentName,
                    style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _C.textPrimary)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _metric('Gross', _money(r.grossRefund), _C.warning),
                    const SizedBox(width: 16),
                    _metric('Deduction', _money(r.deduction), _C.textMuted),
                    const SizedBox(width: 16),
                    _metric('Net Refunded', _money(r.netRefunded), _C.success),
                  ],
                ),
                const SizedBox(height: 4),
                 Text('Reason: ${r.reason}',
                     style: const TextStyle(fontSize: 11, color: _C.textMuted),
                     overflow: TextOverflow.ellipsis,
                     maxLines: 2),
                 const SizedBox(height: 2),
                 Text('Created: ${r.createdAt.split('T')[0]}',
                     style: const TextStyle(fontSize: 11, color: _C.textMuted)),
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

  Widget _exportRow(RefundReport report) {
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

  Future<void> _confirmExportPdf(BuildContext context, RefundReport report) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Export PDF'),
        content: Text('Download "Refund Report" as PDF?'),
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

  Future<void> _exportPdf(RefundReport report) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await exportFeesReportPdf(
        filename: 'refund_report',
        title: 'Refund Report',
        subtitle: 'Refund Details & Net Refunded Summary',
        headers: ['Refund ID', 'Receipt No', 'Student', 'Student ID', 'Fee Type', 'Reason', 'Gross Refund', 'Deduction', 'Net Refunded', 'Status', 'Created At'],
        rows: [for (final r in report.rows) [r.id, r.receiptNo, r.studentName, r.admissionNo ?? r.studentId, r.feeType, r.reason, r.grossRefund.round().toString(), r.deduction.round().toString(), r.netRefunded.round().toString(), r.status, r.createdAt.split('T')[0]]],
      );
      messenger.showSnackBar(const SnackBar(content: Text('Refund report exported as PDF')));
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
