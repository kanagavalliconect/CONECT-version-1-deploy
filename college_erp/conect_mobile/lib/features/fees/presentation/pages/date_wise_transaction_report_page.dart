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

class DateWiseTransactionReportPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const DateWiseTransactionReportPage({super.key, this.collegeId});

  @override
  ConsumerState<DateWiseTransactionReportPage> createState() => _DateWiseTransactionReportPageState();
}

class _DateWiseTransactionReportPageState extends ConsumerState<DateWiseTransactionReportPage>
    with AutoRefreshOnResume<DateWiseTransactionReportPage> {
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
    ref.invalidate(dateWiseTransactionReportProvider(_buildFilters()));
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
    final reportAsync = ref.watch(dateWiseTransactionReportProvider(_buildFilters()));
    return Scaffold(
      backgroundColor: _C.background,
      appBar: AppBar(
        backgroundColor: _C.primary,
        foregroundColor: Colors.white,
        title: const Text('Date-wise Transaction Report', style: TextStyle(fontWeight: FontWeight.bold)),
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
              onRetry: () => ref.invalidate(dateWiseTransactionReportProvider(_buildFilters()))),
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
                Text('Date-wise Transaction Report',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900)),
                SizedBox(height: 3),
                Text('Daily Collection & Transaction Analysis',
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
            child: const Icon(Icons.calendar_today_rounded,
                color: Colors.white, size: 24),
          ),
        ],
      ),
    );
  }

  Widget _filterRow(DateWiseTransactionReport report) {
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
              items: ['All', 'SUCCESS', 'REFUNDED', 'FAILED']
                  .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                  .toList(),
              onChanged: (v) => setState(() {
                _statusFilter = v!;
                _page = 1;
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryCards(DateWiseTransactionReport report) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16, 0, 16, 12 + MediaQuery.of(context).padding.bottom,
      ),
      child: Column(
        children: [
          Row(
            children: [
              _summaryCard('Total Transactions', '${report.totalTransactions}',
                  _C.primary, Icons.receipt_long_rounded),
              const SizedBox(width: 12),
              _summaryCard('Total Amount', _money(report.totalAmount), _C.success,
                  Icons.attach_money_rounded),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _summaryCard(
                  'Avg/Day',
                  report.dayWise.isEmpty
                      ? '₹0'
                      : _money(report.totalAmount / report.dayWise.length),
                  _C.warning,
                  Icons.show_chart_rounded),
              const SizedBox(width: 12),
              _summaryCard('Days Covered', '${report.dayWise.length}',
                  _C.textMuted, Icons.date_range_rounded),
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

  Widget _rowsList(DateWiseTransactionReport report) {
    if (report.rows.isEmpty) {
      return _empty(
          icon: Icons.calendar_today_rounded,
          title: 'No transactions',
          subtitle: 'No transactions for the selected filters.');
    }
    return Column(
      children: [
        const SizedBox(height: 8),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text('Daily Summary',
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w800, color: _C.textPrimary)),
        ),
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            16, 0, 16, 8 + MediaQuery.of(context).padding.bottom,
          ),
          itemCount: report.dayWise.length,
          itemBuilder: (_, i) {
            final d = report.dayWise[i];
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 0,
              color: _C.surface,
              child: ListTile(
                leading: CircleAvatar(
                  radius: 18,
                  backgroundColor: _C.primaryLight,
                  child: Icon(Icons.calendar_today_rounded, size: 16, color: _C.primary),
                ),
                title: Text(d.date,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: _C.textPrimary)),
                subtitle: Text('${d.count} transactions',
                    style: const TextStyle(fontSize: 11, color: _C.textMuted)),
                trailing: Text(_money(d.amount),
                    style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: _C.success)),
              ),
            );
          },
        ),
        const Divider(height: 24),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text('Transaction Details',
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w800, color: _C.textPrimary)),
        ),
        Expanded(
          child: ListView.builder(
            padding: EdgeInsets.fromLTRB(
              16, 0, 16, 16 + MediaQuery.of(context).padding.bottom,
            ),
            itemCount: report.rows.length,
            itemBuilder: (_, i) {
              final r = report.rows[i];
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                shape:
                    RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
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
                              child: Text(r.receiptNo,
                                  style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: _C.textPrimary))),
                          Text(_money(r.amount),
                              style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w900,
                                  color: _C.success)),
                        ],
                      ),
                       const SizedBox(height: 6),
                       Wrap(
                         spacing: 8,
                         runSpacing: 4,
                         children: [
                           _chip(r.date, _C.primary),
                           _chip(r.time, _C.warning),
                           _chip(r.mode, _C.textMuted),
                           _chip(r.status,
                               r.status == 'REFUNDED' ? _C.warning : _C.success),
                         ],
                       ),
                       const SizedBox(height: 4),
                       Text('${r.studentName} (${r.admissionNo ?? r.studentId})',
                           style: const TextStyle(
                               fontSize: 12.5,
                               fontWeight: FontWeight.w600,
                               color: _C.textPrimary),
                           overflow: TextOverflow.ellipsis,
                           maxLines: 1),
                       const SizedBox(height: 2),
                       Text('${r.feeType} · ${r.reference}',
                           style: const TextStyle(fontSize: 11, color: _C.textMuted),
                           overflow: TextOverflow.ellipsis,
                           maxLines: 1),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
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

  Widget _exportRow(DateWiseTransactionReport report) {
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

  Future<void> _confirmExportPdf(BuildContext context, DateWiseTransactionReport report) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Export PDF'),
        content: Text('Download "Date-wise Transaction Report" as PDF?'),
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

  Future<void> _exportPdf(DateWiseTransactionReport report) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await exportFeesReportPdf(
        filename: 'date_wise_transactions',
        title: 'Date-wise Transaction Report',
        subtitle: 'Daily Collection & Transaction Analysis',
        headers: ['Receipt No', 'Date', 'Time', 'Student', 'Student ID', 'Fee Type', 'Mode', 'Amount', 'Status', 'Reference'],
        rows: [for (final r in report.rows) [r.receiptNo, r.date, r.time, r.studentName, r.admissionNo ?? r.studentId, r.feeType, r.mode, r.amount.round().toString(), r.status, r.reference]],
      );
      messenger.showSnackBar(const SnackBar(content: Text('Date-wise transactions exported as PDF')));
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
