import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../college_academic/data/models/academic_models.dart';
import '../../../college_academic/presentation/providers/college_academic_provider.dart';
import '../../../attendance/data/attendance_models.dart';
import '../../../attendance/presentation/attendance_providers.dart';

class AttendanceReportsPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const AttendanceReportsPage({super.key, this.collegeId});

  @override
  ConsumerState<AttendanceReportsPage> createState() => _AttendanceReportsPageState();
}

class _AttendanceReportsPageState extends ConsumerState<AttendanceReportsPage> {
  static const _maroon = AppColors.primary;

  String? _collegeId;
  bool _loading = false;

  List<CourseOffering> _offerings = [];
  CourseOffering? _offering;
  List<Semester> _semesters = [];
  Semester? _semester;
  DateTime _date = DateTime.now();

  AttendanceStatsModel? _stats;
  ShortageResult? _shortage;
  List<AttendanceRosterEntry> _roster = [];

  @override
  void initState() {
    super.initState();
    _bootstrap();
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

  Future<void> _bootstrap() async {
    _collegeId = _college;
    if (_collegeId == null || _collegeId!.isEmpty) return;
    final academic = ref.read(collegeAcademicProvider.notifier);
    await academic.loadOfferings(_collegeId!);
    if (!mounted) return;
    setState(() {
      _offerings = List<CourseOffering>.from(academic.offerings);
      _offering = _offerings.isNotEmpty ? _offerings.first : null;
    });
    if (_offering != null) await _loadSemesters(_offering!);
  }

  Future<void> _loadSemesters(CourseOffering offering) async {
    final academic = ref.read(collegeAcademicProvider.notifier);
    await academic.loadSemesters(_collegeId!, courseOfferingId: offering.id);
    if (!mounted) return;
    setState(() {
      _semesters = List<Semester>.from(academic.semesters);
      _semester = _semesters.isNotEmpty ? _semesters.first : null;
    });
    if (_semester != null) await _loadAll();
  }

  Future<void> _loadAll() async {
    if (_offering == null || _semester == null) return;
    setState(() => _loading = true);
    try {
      final repo = ref.read(attendanceRepositoryProvider);
      final dateStr = _fmtDate(_date);
      final results = await Future.wait([
        repo.getStats(collegeId: _collegeId!, courseOfferingId: _offering!.id, semesterId: _semester!.id, date: dateStr),
        repo.getShortage(collegeId: _collegeId!, courseOfferingId: _offering!.id, semesterId: _semester!.id),
        repo.getDaily(collegeId: _collegeId!, courseOfferingId: _offering!.id, semesterId: _semester!.id, date: dateStr),
      ]);
      if (!mounted) return;
      setState(() {
        _stats = results[0] as AttendanceStatsModel;
        _shortage = results[1] as ShortageResult;
        _roster = results[2] as List<AttendanceRosterEntry>;
      });
    } catch (e) {
      _toast('Failed: $e', AppColors.danger);
    } finally {
      if (mounted) setState(() => _loading = false);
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
      await _loadAll();
    }
  }

  void _toast(String msg, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: color, behavior: SnackBarBehavior.floating),
    );
  }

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
        title: const Text('Attendance Reports',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 19, letterSpacing: -0.3)),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _loadAll,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    16, 16, 16, 16 + MediaQuery.of(context).padding.bottom,
                  ),
                  children: [
                    _filterCard(),
                    const SizedBox(height: 14),
                    _summaryGrid(),
                    const SizedBox(height: 14),
                    _exportRow(),
                    const SizedBox(height: 14),
                    _rosterCard(),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _filterCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: _maroon.withOpacity(0.06), blurRadius: 14, offset: const Offset(0, 4))],
      ),
      child: Row(
        children: [
          Expanded(child: _dropdownBox('Course', _offering == null ? 'Select' : _offeringShort(_offering!), _offerings.map((o) => DropdownMenuItem(value: o, child: Text(_offeringShort(o), overflow: TextOverflow.ellipsis))).toList(), _offering, (v) async {
            setState(() { _offering = v; _semesters = []; _semester = null; });
            if (v != null) await _loadSemesters(v);
          })),
          const SizedBox(width: 10),
          Expanded(child: _dropdownBox('Semester', _semester?.name ?? 'Select', _semesters.map((s) => DropdownMenuItem(value: s, child: Text(s.name, overflow: TextOverflow.ellipsis))).toList(), _semester, (v) async {
            setState(() => _semester = v);
            if (v != null) await _loadAll();
          })),
          const SizedBox(width: 10),
          InkWell(
            onTap: _pickDate,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              decoration: BoxDecoration(color: const Color(0xFFF5F7FA), borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFFE3E7EE))),
              child: const Icon(Icons.today_rounded, size: 18, color: _maroon),
            ),
          ),
        ],
      ),
    );
  }

  String _offeringShort(CourseOffering o) {
    final code = o.courseCode.isNotEmpty ? o.courseCode : o.courseName;
    return '$code • ${o.yearLabel}';
  }

  Widget _dropdownBox<T>(String label, String hint, List<DropdownMenuItem<T>> items, T? selected, ValueChanged<T?> onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 10, color: Color(0xFF9C8A90), fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(color: const Color(0xFFF5F7FA), borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFFE3E7EE))),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              isExpanded: true,
              value: selected,
              hint: Text(hint, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: Color(0xFF24151B))),
              items: items,
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }

  Widget _summaryGrid() {
    final s = _stats;
    final pct = s?.percent ?? 0;
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 1.5,
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      children: [
        _statCard('Total Students', '${s?.total ?? 0}', _maroon, Icons.people_rounded),
        _statCard('Present', '${s?.present ?? 0}', const Color(0xFF10B981), Icons.check_circle_rounded),
        _statCard('Absent', '${s?.absent ?? 0}', const Color(0xFFEF4444), Icons.cancel_rounded),
        _statCard('Attendance %', '${pct.toStringAsFixed(0)}%', _maroon, Icons.pie_chart_rounded),
        _statCard('On Leave', '${s?.leave ?? 0}', const Color(0xFFF59E0B), Icons.event_busy_rounded),
        _statCard('Shortage Alerts', '${(_shortage?.critical ?? 0) + (_shortage?.warning ?? 0)}', const Color(0xFFDC2626), Icons.warning_amber_rounded),
      ],
    );
  }

  Widget _statCard(String label, String value, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: color.withOpacity(0.08), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 20),
          const Spacer(),
          Text(value, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 20, color: color)),
          Text(label, style: const TextStyle(fontSize: 10.5, color: Color(0xFF6B7280), fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _exportRow() {
    return Row(
      children: [
        Expanded(
          child: _exportButton('Export PDF', Icons.picture_as_pdf_rounded, const Color(0xFFEF4444), () => _toast('PDF export coming soon', AppColors.textMuted)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _exportButton('Export Excel', Icons.table_chart_rounded, const Color(0xFF10B981), () => _toast('Excel export coming soon', AppColors.textMuted)),
        ),
      ],
    );
  }

  Widget _exportButton(String label, IconData icon, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: color.withOpacity(0.10),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 12.5)),
          ],
        ),
      ),
    );
  }

  Widget _rosterCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: _maroon.withOpacity(0.06), blurRadius: 14, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('Student-wise (today)', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: Color(0xFF1F2937))),
              const Spacer(),
              Text(_fmtDisplay(_date), style: const TextStyle(fontSize: 11, color: Color(0xFF9C8A90), fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 8),
          if (_roster.isEmpty)
            const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Center(child: Text('No students enrolled', style: TextStyle(color: Color(0xFF9C8A90)))))
          else
            ..._roster.map((r) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Expanded(child: Text(r.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF1F2937)))),
                      Text(r.rollNumber ?? '-', style: const TextStyle(fontSize: 11, color: Color(0xFF9C8A90))),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: _statusColor(r.status).withOpacity(0.12), borderRadius: BorderRadius.circular(8)),
                        child: Text(r.status ?? 'UNMARKED', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: _statusColor(r.status))),
                      ),
                    ],
                  ),
                )),
        ],
      ),
    );
  }

  Color _statusColor(String? status) {
    switch (status) {
      case 'PRESENT':
        return const Color(0xFF10B981);
      case 'ABSENT':
        return const Color(0xFFEF4444);
      case 'LATE':
        return const Color(0xFFF59E0B);
      case 'LEAVE':
        return const Color(0xFF6B7280);
      default:
        return const Color(0xFF9C8A90);
    }
  }
}
