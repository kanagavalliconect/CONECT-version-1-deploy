import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../staff/data/models/staff_model.dart';
import '../../../staff/data/repositories/staff_repository.dart';
import '../../../staff/presentation/providers/staff_provider.dart';

class StaffAttendancePage extends ConsumerStatefulWidget {
  final String? collegeId;
  const StaffAttendancePage({super.key, this.collegeId});

  @override
  ConsumerState<StaffAttendancePage> createState() => _StaffAttendancePageState();
}

class _StaffAttendancePageState extends ConsumerState<StaffAttendancePage> {
  static const _maroon = AppColors.primary;

  bool _loading = false;
  bool _busy = false;
  String? _deptFilter; // null = All

  List<StaffModel> _staff = [];
  final Map<String, String> _status = {}; // staffId -> status
  DateTime _date = DateTime.now();

  @override
  void initState() {
    super.initState();
    _load();
  }

  String get _college =>
      widget.collegeId ?? ref.read(authProvider).user?.collegeId ?? '';

  String _fmtDate(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)}';
  }

  String _fmtDisplay(DateTime d) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${months[d.month - 1]} ${d.day}, ${d.year}';
  }

  List<String> get _departments {
    final set = <String>{};
    for (final s in _staff) {
      final d = s.departmentName ?? s.department;
      if (d != null && d.isNotEmpty) set.add(d);
    }
    final list = set.toList()..sort();
    return ['All', ...list];
  }

  List<StaffModel> get _filtered {
    if (_deptFilter == null || _deptFilter == 'All') return _staff;
    return _staff.where((s) => (s.departmentName ?? s.department) == _deptFilter).toList();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final repo = ref.read(staffRepositoryProvider);
      final dateStr = _fmtDate(_date);
      final results = await Future.wait([
        repo.listStaff(page: 1, take: 100),
        repo.listAttendance(startDate: dateStr, endDate: dateStr),
      ]);
      if (!mounted) return;
      final staffResult = results[0] as StaffPaginatedResult;
      final attendance = results[1] as List<StaffAttendanceModel>;
      setState(() {
        _staff = staffResult.staff;
        _status
          ..clear()
          ..addAll({for (final a in attendance) a.staffId: a.status});
        if (_deptFilter != null && _deptFilter != 'All' && !_departments.contains(_deptFilter)) {
          _deptFilter = null;
        }
      });
    } catch (e) {
      _toast('Failed: $e', AppColors.danger);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _mark(StaffModel s, String status) async {
    if (_status[s.id] != null && _status[s.id]!.isNotEmpty) {
      _toast('Already marked for this date', AppColors.danger);
      return;
    }
    setState(() => _busy = true);
    try {
      final repo = ref.read(staffRepositoryProvider);
      await repo.markAttendance({
        'staffId': s.id,
        'date': _fmtDate(_date),
        'status': status,
      });
      if (!mounted) return;
      setState(() => _status[s.id] = status);
      _toast('Marked ${s.name} as $status', const Color(0xFF2E9E5B));
    } catch (e) {
      _toast('Failed: $e', AppColors.danger);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() => _date = picked);
      await _load();
    }
  }

  void _toast(String msg, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: color, behavior: SnackBarBehavior.floating),
    );
  }

  int get _presentCount => _status.values.where((s) => s == 'PRESENT').length;
  int get _absentCount => _status.values.where((s) => s == 'ABSENT').length;
  int get _unmarkedCount => _staff.where((s) => (_status[s.id] ?? '').isEmpty).length;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      appBar: AppBar(
        foregroundColor: AppColors.textOnPrimary,
        backgroundColor: AppColors.primary,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded, color: Colors.white, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Staff Attendance',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 19, letterSpacing: -0.3)),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    16, 16, 16, 16 + MediaQuery.of(context).padding.bottom,
                  ),
                children: [
                  _filterCard(),
                  const SizedBox(height: 14),
                  _summaryRow(),
                  const SizedBox(height: 14),
                  ..._filtered.map((s) => _staffCard(s)),
                  if (_filtered.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Center(child: Text('No staff found', style: TextStyle(color: Color(0xFF9C8A90)))),
                    ),
                ],
              ),
            ),
          ),
    );
  }

  Widget _filterCard() {
    final depts = _departments;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: _maroon.withOpacity(0.06), blurRadius: 14, offset: const Offset(0, 4))],
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F7FA),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE3E7EE)),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  isExpanded: true,
                  value: _deptFilter ?? 'All',
                  hint: const Text('All', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  items: depts.map((d) => DropdownMenuItem(value: d, child: Text(d, overflow: TextOverflow.ellipsis))).toList(),
                  onChanged: (v) => setState(() => _deptFilter = v),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: InkWell(
              onTap: _pickDate,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F7FA),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE3E7EE)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.today_rounded, size: 16, color: _maroon),
                    const SizedBox(width: 8),
                    Expanded(child: Text(_fmtDisplay(_date), overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: Color(0xFF24151B)))),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow() {
    return Row(
      children: [
        Expanded(child: _summaryCard('Present', '$_presentCount', const Color(0xFF10B981))),
        const SizedBox(width: 10),
        Expanded(child: _summaryCard('Absent', '$_absentCount', const Color(0xFFEF4444))),
        const SizedBox(width: 10),
        Expanded(child: _summaryCard('Unmarked', '$_unmarkedCount', const Color(0xFF9C8A90))),
      ],
    );
  }

  Widget _summaryCard(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [BoxShadow(color: color.withOpacity(0.08), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Column(
        children: [
          Text(value, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 20, color: color)),
          Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF9C8A90), fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _staffCard(StaffModel s) {
    final current = _status[s.id] ?? '';
    final color = _statusColor(current);
    final dept = s.departmentName ?? s.department ?? '-';
    final trimmed = s.name.trim();
    final initial = trimmed.isNotEmpty ? trimmed[0].toUpperCase() : '?';
    final marked = current.isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [BoxShadow(color: const Color(0xFF2B4C9B).withOpacity(0.05), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: color.withOpacity(0.15),
            child: Text(initial, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 15)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Color(0xFF1F2937))),
                Text('${s.employeeId}  •  $dept', style: const TextStyle(fontSize: 11, color: Color(0xFF6B7280))),
              ],
            ),
          ),
          if (marked)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(10)),
              child: Text(current, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11, color: color)),
            )
          else
            Wrap(
              spacing: 6,
              children: [
                _chip('P', 'PRESENT', s),
                _chip('A', 'ABSENT', s),
                _chip('L', 'LATE', s),
              ],
            ),
        ],
      ),
    );
  }

  Widget _chip(String letter, String status, StaffModel s) {
    final target = _statusColor(status);
    return GestureDetector(
      onTap: _busy ? null : () => _mark(s, status),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFF5F7FA),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFE3E7EE)),
        ),
        child: Text(letter, style: TextStyle(color: target, fontWeight: FontWeight.w900, fontSize: 12)),
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'PRESENT':
        return const Color(0xFF10B981);
      case 'ABSENT':
        return const Color(0xFFEF4444);
      case 'LATE':
        return const Color(0xFFF59E0B);
      default:
        return const Color(0xFF9C8A90);
    }
  }
}
