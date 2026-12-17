import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../../core/navigation/auto_refresh.dart';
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

class IndividualStudentFeeStatementPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const IndividualStudentFeeStatementPage({super.key, this.collegeId});

  @override
  ConsumerState<IndividualStudentFeeStatementPage> createState() => _IndividualStudentFeeStatementPageState();
}

class _IndividualStudentFeeStatementPageState extends ConsumerState<IndividualStudentFeeStatementPage>
    with AutoRefreshOnResume<IndividualStudentFeeStatementPage> {
  final TextEditingController _search = TextEditingController();
  String _rollNumber = '';
  String _admissionNo = '';
  String _name = '';
  String _feeTypeFilter = 'All';
  int? _semester;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  void refreshOnResume() {
    ref.invalidate(individualStudentFeeStatementProvider(_buildFilters()));
  }

  String get _college =>
      widget.collegeId ?? ref.read(authProvider).user?.collegeId ?? '';

  ({String collegeId, String? rollNumber, String? admissionNo, String? name, String? student, String? academicYear, int? semester, String? feeType, String? department, String? course}) _buildFilters() => (
    collegeId: _college,
    rollNumber: _rollNumber,
    admissionNo: _admissionNo,
    name: _name,
    student: null,
    academicYear: ref.read(feesAcademicYearProvider),
    semester: _semester,
    feeType: _feeTypeFilter == 'All' ? null : _feeTypeFilter,
    department: null,
    course: null,
  );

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
    final statementAsync = ref.watch(individualStudentFeeStatementProvider(_buildFilters()));

    return Scaffold(
      backgroundColor: _C.background,
      body: SafeArea(
        child: Column(
          children: [
            _header(),
            _searchSection(),
            Expanded(child: statementAsync.when(
              loading: () => const Center(child: CircularProgressIndicator(color: _C.primary)),
              error: (e, _) => _empty(icon: Icons.error_outline_rounded, title: 'Could not load', subtitle: e.toString().replaceFirst('Exception: ', ''), onRetry: () => ref.invalidate(individualStudentFeeStatementProvider(_buildFilters()))),
              data: (stmt) => _statementView(stmt),
            )),
          ],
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
        IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.arrow_back_rounded, color: Colors.white)), const SizedBox(width: 4),
        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Student Fee Statement', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)), SizedBox(height: 3), Text('Individual Fee Details & Payment History', style: TextStyle(color: Colors.white70, fontSize: 12.5, fontWeight: FontWeight.w600))])),
        Container(width: 44, height: 44, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), shape: BoxShape.circle), child: const Icon(Icons.person_search_rounded, color: Colors.white, size: 24)),
      ]),
    );
  }

  Widget _searchSection() {
    return Padding(padding: const EdgeInsets.all(16), child: Column(children: [
      TextField(controller: _search, decoration: InputDecoration(labelText: 'Search Student (Roll No / Admission No / Name)', prefixIcon: const Icon(Icons.search_rounded), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), filled: true, fillColor: _C.surface), onSubmitted: (_) => _searchStudent()),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: TextField(decoration: InputDecoration(labelText: 'Roll No', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), filled: true, fillColor: _C.surface), onChanged: (v) => _rollNumber = v)),
        const SizedBox(width: 12),
        Expanded(child: TextField(decoration: InputDecoration(labelText: 'Admission No', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), filled: true, fillColor: _C.surface), onChanged: (v) => _admissionNo = v)),
      ]),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: TextField(decoration: InputDecoration(labelText: 'Name', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), filled: true, fillColor: _C.surface), onChanged: (v) => _name = v)),
        const SizedBox(width: 12),
        Expanded(child: DropdownButtonFormField<String>(value: _feeTypeFilter, decoration: InputDecoration(labelText: 'Fee Type', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), filled: true, fillColor: _C.surface), items: ['All', 'TUITION', 'HOSTEL', 'LIBRARY', 'EXAM', 'TRANSPORT', 'OTHER'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(), onChanged: (v) => setState(() => _feeTypeFilter = v!))),
      ]),
      const SizedBox(height: 12),
      FilledButton.icon(onPressed: _searchStudent, style: FilledButton.styleFrom(backgroundColor: _C.primary, minimumSize: const Size(double.infinity, 48)), icon: const Icon(Icons.search_rounded), label: const Text('Search Student', style: TextStyle(fontWeight: FontWeight.w800))),
    ]));
  }

  void _searchStudent() {
    setState(() {
      if (_search.text.isNotEmpty && _rollNumber.isEmpty && _admissionNo.isEmpty && _name.isEmpty) {
        _name = _search.text.trim();
      }
    });
    ref.invalidate(individualStudentFeeStatementProvider(_buildFilters()));
  }

  Widget _statementView(IndividualStudentFeeStatement stmt) {
    final s = stmt.student;
    final sum = stmt.summary;
    return SingleChildScrollView(padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(context).padding.bottom), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _studentProfileCard(s),
      const SizedBox(height: 16),
      _summaryCards(sum),
      const SizedBox(height: 16),
      const Text('Fee Breakdown', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _C.textPrimary)),
      const SizedBox(height: 12),
      ...stmt.breakdown.map((f) => _feeDetailCard(f)).toList(),
      const SizedBox(height: 16),
      _exportRow(stmt),
    ]));
  }

  Widget _studentProfileCard(StudentProfile s) {
    return Container(width: double.infinity, padding: const EdgeInsets.all(16), decoration: BoxDecoration(gradient: _C.gradient, borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: _C.primary.withValues(alpha: 0.28), blurRadius: 20, offset: const Offset(0, 10))]), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [CircleAvatar(radius: 28, backgroundColor: Colors.white.withValues(alpha: 0.2), child: Text(s.name.isNotEmpty ? s.name[0] : '?', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold))), const SizedBox(width: 16), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(s.name, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)), const SizedBox(height: 2), Text(s.admissionNo, style: const TextStyle(color: Colors.white70, fontSize: 12.5, fontWeight: FontWeight.w600))]))]),
      const SizedBox(height: 16),
      Wrap(spacing: 12, runSpacing: 8, children: [
        _infoChip('Roll No', s.rollNumber.isEmpty ? '—' : s.rollNumber),
        _infoChip('Department', s.department.isEmpty ? '—' : s.department),
        _infoChip('Course', s.course.isEmpty ? '—' : s.course),
        _infoChip('Semester', s.semester.toString()),
        _infoChip('Email', s.email.isEmpty ? '—' : s.email),
        _infoChip('Phone', s.phone.isEmpty ? '—' : s.phone),
      ]),
    ]));
  }

  Widget _infoChip(String label, String value) {
    return Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(20)), child: Row(mainAxisSize: MainAxisSize.min, children: [Text('$label: ', style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600)), Flexible(child: Text(value, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800), overflow: TextOverflow.ellipsis))]));
  }

  Widget _summaryCards(StudentFeeStatementSummary sum) {
    return Padding(padding: const EdgeInsets.symmetric(horizontal: 0), child: Column(children: [
      Row(children: [_summaryCard('Total Demand', _money(sum.totalDemand), _C.warning, Icons.attach_money_rounded), const SizedBox(width: 12), _summaryCard('Total Paid', _money(sum.totalPaid), _C.success, Icons.check_circle_rounded)]),
      const SizedBox(height: 12),
      Row(children: [_summaryCard('Concession', _money(sum.totalConcession), _C.primary, Icons.discount_rounded), const SizedBox(width: 12), _summaryCard('Balance Due', _money(sum.totalBalance), sum.totalBalance > 0 ? _C.danger : _C.success, Icons.pending_rounded)]),
    ]));
  }

  Widget _summaryCard(String label, String value, Color color, IconData icon) {
    return Expanded(child: Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: _C.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: _C.border), boxShadow: [BoxShadow(color: _C.primary.withValues(alpha: 0.04), blurRadius: 12, offset: const Offset(0, 6))]), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(width: 34, height: 34, decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)), child: Icon(icon, color: color, size: 17)),
      const SizedBox(height: 10), Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: _C.textPrimary)),
      const SizedBox(height: 2), Text(label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: _C.textMuted))])));
  }

  Widget _feeDetailCard(StudentFeeDetail f) {
    return Card(margin: const EdgeInsets.only(bottom: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), elevation: 0, color: _C.surface, child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Expanded(child: Text(f.feeType, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _C.textPrimary))), Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: _statusColor(f.status).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)), child: Text(f.status, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: _statusColor(f.status))))]),
      const SizedBox(height: 8),
       Row(children: [Expanded(child: Text('${f.academicYear} · Sem ${f.semester}', style: const TextStyle(fontSize: 11, color: _C.textMuted), overflow: TextOverflow.ellipsis)), if (f.feeHeadName != null) ...[const SizedBox(width: 12), Expanded(child: Text('Head: ${f.feeHeadName}', style: const TextStyle(fontSize: 11, color: _C.textMuted), overflow: TextOverflow.ellipsis))]]),
      const SizedBox(height: 12),
      Row(children: [_metric('Demand', _money(f.demand), _C.textPrimary), const SizedBox(width: 16), _metric('Paid', _money(f.paid), _C.success), const SizedBox(width: 16), _metric('Balance', _money(f.balance), f.balance > 0 ? _C.danger : _C.success)]),
       if (f.payments.isNotEmpty) ...[const SizedBox(height: 12), const Divider(), const Text('Payment History', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: _C.textPrimary)), const SizedBox(height: 8), ...f.payments.map((p) => Padding(padding: const EdgeInsets.only(bottom: 6), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Expanded(child: Text('${p.receiptNo} · ${p.mode} · ${p.paidAt.split('T')[0]}', style: const TextStyle(fontSize: 11, color: _C.textMuted), overflow: TextOverflow.ellipsis)), const SizedBox(width: 8), Text(_money(p.amount), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11, color: _C.success))]))).toList()],
       if (f.refunds.isNotEmpty) ...[const SizedBox(height: 12), const Divider(), const Text('Refunds', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: _C.warning)), const SizedBox(height: 8), ...f.refunds.map((r) => Padding(padding: const EdgeInsets.only(bottom: 6), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Expanded(child: Text('${r['reason']} · ${r['createdAt']?.toString().split('T')[0]}', style: const TextStyle(fontSize: 11, color: _C.textMuted), overflow: TextOverflow.ellipsis)), const SizedBox(width: 8), Text(_money((r['amount'] as num?)?.toDouble() ?? 0), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11, color: _C.warning))]))).toList()],
    ])));
  }

  Widget _metric(String label, String value, Color color) {
    return Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: _C.textMuted)), const SizedBox(height: 2), Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: color))]));
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'PAID':
        return _C.success;
      case 'PARTIAL':
        return _C.warning;
      case 'OVERDUE':
        return _C.danger;
      default:
        return _C.textMuted;
    }
  }

  Widget _exportRow(IndividualStudentFeeStatement stmt) {
    return Padding(padding: const EdgeInsets.fromLTRB(0, 8, 0, 16), child: Row(children: [Expanded(child: _exportButton('Export PDF', Icons.table_view_rounded, () => _exportPdf(stmt)))]));
  }

  Widget _exportButton(String label, IconData icon, VoidCallback onTap) {
    return InkWell(onTap: onTap, borderRadius: BorderRadius.circular(14), child: Container(padding: const EdgeInsets.symmetric(vertical: 14), decoration: BoxDecoration(color: _C.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: _C.primary.withValues(alpha: 0.3))), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(icon, color: _C.primary, size: 19), const SizedBox(width: 8), Text(label, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: _C.primary))])));
  }

  Future<void> _exportPdf(IndividualStudentFeeStatement stmt) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await exportFeesReportPdf(
        filename: 'student_fee_statement_${stmt.student.admissionNo}',
        title: 'Student Fee Statement',
        subtitle: 'Individual Fee Details & Payment History',
        headers: ['Student ID', 'Roll No', 'Name', 'Department', 'Course', 'Academic Year', 'Semester', 'Fee Type', 'Head', 'Demand', 'Paid', 'Balance', 'Due Date', 'Status'],
        rows: [for (final f in stmt.breakdown) [stmt.student.admissionNo, stmt.student.rollNumber, stmt.student.name, stmt.student.department, stmt.student.course, f.academicYear, f.semester.toString(), f.feeType, f.feeHeadName ?? '', f.demand.round().toString(), f.paid.round().toString(), f.balance.round().toString(), f.dueDate.split('T')[0], f.status]],
      );
      messenger.showSnackBar(const SnackBar(content: Text('Student statement exported as PDF')));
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
