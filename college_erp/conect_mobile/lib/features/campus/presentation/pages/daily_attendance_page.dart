import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../college_academic/data/models/academic_models.dart';
import '../../../college_academic/presentation/providers/college_academic_provider.dart';
import '../../../attendance/data/attendance_models.dart';
import '../../../attendance/presentation/attendance_providers.dart';

enum DailyStatus { present, absent, late, leave }

class DailyAttendancePage extends ConsumerStatefulWidget {
  final String? collegeId;
  const DailyAttendancePage({super.key, this.collegeId});

  @override
  ConsumerState<DailyAttendancePage> createState() => _DailyAttendancePageState();
}

class _DailyAttendancePageState extends ConsumerState<DailyAttendancePage> {
  static const _blue = Color(0xFF1E3A8A);

  String? _collegeId;
  bool _loading = false;
  bool _saving = false;
  bool _selectAllPresent = false;

  List<CourseOffering> _offerings = [];
  CourseOffering? _offering;
  List<Semester> _semesters = [];
  Semester? _semester;
  DateTime _date = DateTime.now();

  final List<AttendanceRosterEntry> _roster = [];
  final Map<String, String> _status = {};

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  String get _college {
    return widget.collegeId ??
        ref.read(authProvider).user?.collegeId ??
        '';
  }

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
    if (_collegeId == null || _collegeId!.isEmpty) {
      _toast('No college context', AppColors.danger);
      return;
    }
    final academic = ref.read(collegeAcademicProvider.notifier);
    await academic.loadOfferings(_collegeId!);
    if (!mounted) return;
    setState(() {
      _offerings = List<CourseOffering>.from(academic.offerings);
      _offering = _offerings.isNotEmpty ? _offerings.first : null;
    });
    if (_offering != null) {
      await _loadSemesters(_offering!);
    }
  }

  Future<void> _loadSemesters(CourseOffering offering) async {
    final academic = ref.read(collegeAcademicProvider.notifier);
    await academic.loadSemesters(_collegeId!, courseOfferingId: offering.id);
    if (!mounted) return;
    setState(() {
      _semesters = List<Semester>.from(academic.semesters);
      _semester = _semesters.isNotEmpty ? _semesters.first : null;
    });
    if (_semester != null) {
      await _loadRoster();
    }
  }

  Future<void> _loadRoster() async {
    if (_offering == null || _semester == null) return;
    setState(() => _loading = true);
    try {
      final repo = ref.read(attendanceRepositoryProvider);
      final list = await repo.getDaily(
        collegeId: _collegeId!,
        courseOfferingId: _offering!.id,
        semesterId: _semester!.id,
        date: _fmtDate(_date),
      );
      if (!mounted) return;
      setState(() {
        _roster
          ..clear()
          ..addAll(list);
        _status
          ..clear()
          ..addAll({for (final r in list) r.studentId: r.status ?? ''});
        _selectAllPresent = false;
      });
    } catch (e) {
      _toast('Failed: $e', AppColors.danger);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _setStatus(String studentId, String status) {
    setState(() => _status[studentId] = status);
  }

  void _toggleAll() {
    setState(() {
      _selectAllPresent = !_selectAllPresent;
      final status = _selectAllPresent ? 'PRESENT' : '';
      for (final s in _roster) {
        _status[s.studentId] = status;
      }
    });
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
      await _loadRoster();
    }
  }

  Future<void> _save() async {
    if (_offering == null || _semester == null) return;
    final records = <Map<String, dynamic>>[];
    _status.forEach((studentId, status) {
      if (status.isNotEmpty) {
        records.add({'studentId': studentId, 'status': status});
      }
    });
    if (records.isEmpty) {
      _toast('Mark at least one student', AppColors.danger);
      return;
    }
    setState(() => _saving = true);
    try {
      final repo = ref.read(attendanceRepositoryProvider);
      await repo.markDaily(
        collegeId: _collegeId!,
        courseOfferingId: _offering!.id,
        semesterId: _semester!.id,
        date: _fmtDate(_date),
        records: records,
      );
      _toast('Attendance saved', const Color(0xFF2E9E5B));
    } catch (e) {
      _toast('Failed: $e', AppColors.danger);
    } finally {
      if (mounted) setState(() => _saving = false);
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
      backgroundColor: const Color(0xFFF2F0F3),
      appBar: AppBar(
        foregroundColor: AppColors.textOnPrimary,
        backgroundColor: AppColors.primary,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded, color: Colors.white, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Daily Attendance',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 19, letterSpacing: -0.4)),
      ),
      body: _collegeId == null || _collegeId!.isEmpty
          ? Center(child: Text('No college context', style: TextStyle(color: AppColors.textMuted)))
          : SafeArea(
              child: Column(
                children: [
                  _filterCard(),
                  const SizedBox(height: 8),
                  _listHeader(),
                  const SizedBox(height: 10),
                  Expanded(child: _loading ? const Center(child: CircularProgressIndicator()) : _rosterList()),
                  const SizedBox(height: 12),
                  _saveButton(),
                  const SizedBox(height: 16),
                ],
              ),
            ),
    );
  }

  Widget _filterCard() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: _blue.withOpacity(0.10), blurRadius: 16, offset: const Offset(0, 6))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _dropdownBox('Course / Offering', _offeringLabel(), _offerings.map((o) => DropdownMenuItem(value: o, child: Text(_offeringShort(o), overflow: TextOverflow.ellipsis))).toList(), _offering, (v) async {
                setState(() {
                  _offering = v;
                  _semesters = [];
                  _semester = null;
                  _roster.clear();
                  _status.clear();
                });
                if (v != null) await _loadSemesters(v);
              })),
              const SizedBox(width: 12),
              Expanded(child: _dropdownBox('Semester', _semester?.name ?? 'Select', _semesters.map((s) => DropdownMenuItem(value: s, child: Text(s.name, overflow: TextOverflow.ellipsis))).toList(), _semester, (v) async {
                setState(() => _semester = v);
                if (v != null) await _loadRoster();
              })),
            ],
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: _pickDate,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F7FA),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  const Icon(Icons.today_rounded, size: 16, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Text(_fmtDisplay(_date), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: Color(0xFF24151B))),
                  const Spacer(),
                  const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: Color(0xFF9C8A90)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _offeringLabel() {
    if (_offering == null) return 'Select course';
    return _offeringShort(_offering!);
  }

  String _offeringShort(CourseOffering o) {
    final code = o.courseCode.isNotEmpty ? o.courseCode : o.courseName;
    return '$code • ${o.yearLabel}';
  }

  Widget _dropdownBox<T>(String label, String value, List<DropdownMenuItem<T>> items, T? selected, ValueChanged<T?> onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF9C8A90), fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF5F7FA),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              isExpanded: true,
              value: selected,
              hint: Text(value, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFF24151B))),
              items: items,
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }

  Widget _listHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Text('Student List (${_roster.length})', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: Color(0xFF24151B))),
          const Spacer(),
          InkWell(
            onTap: _toggleAll,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF10B981).withOpacity(0.10),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF10B981).withOpacity(0.35)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(_selectAllPresent ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, size: 16, color: const Color(0xFF10B981)),
                  const SizedBox(width: 6),
                  const Text('All Present', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Color(0xFF10B981))),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _rosterList() {
    if (_roster.isEmpty) {
      return const Center(child: Text('No students enrolled in this class', style: TextStyle(color: Color(0xFF9C8A90))));
    }
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(
        16, 16, 16, 16 + MediaQuery.of(context).padding.bottom,
      ),
      itemCount: _roster.length,
      itemBuilder: (_, i) => _studentRow(_roster[i]),
    );
  }

  Widget _studentRow(AttendanceRosterEntry s) {
    final current = _status[s.studentId] ?? '';
    final color = _statusColor(current);
    final trimmed = s.name.trim();
    final initial = trimmed.isNotEmpty ? trimmed[0].toUpperCase() : '?';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: CircleAvatar(
          radius: 22,
          backgroundColor: color.withOpacity(0.15),
          child: Text(initial, style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 16)),
        ),
        title: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: Color(0xFF24151B))),
        subtitle: Text('Roll No: ${s.rollNumber ?? '-'}', style: const TextStyle(fontSize: 11.5, color: Color(0xFF9C8A90), fontWeight: FontWeight.w600)),
        trailing: Wrap(
          spacing: 6,
          children: [
            _statusChip('P', 'PRESENT', s.studentId, current),
            _statusChip('A', 'ABSENT', s.studentId, current),
            _statusChip('L', 'LATE', s.studentId, current),
            _statusChip('OL', 'LEAVE', s.studentId, current),
          ],
        ),
      ),
    );
  }

  Widget _statusChip(String letter, String status, String studentId, String current) {
    final target = _statusColor(status);
    final active = current == status;
    return GestureDetector(
      onTap: () => _setStatus(studentId, status),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: active ? target : const Color(0xFFF5F7FA),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: active ? target : AppColors.border, width: active ? 2 : 1),
        ),
        child: Text(letter, style: TextStyle(color: active ? Colors.white : target, fontWeight: FontWeight.w900, fontSize: 11)),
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
      case 'LEAVE':
        return const Color(0xFF6B7280);
      default:
        return const Color(0xFF9C8A90);
    }
  }

  Widget _saveButton() {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16, 0, 16, 16 + MediaQuery.of(context).padding.bottom,
      ),
      child: SizedBox(
        width: double.infinity,
        height: 52,
        child: ElevatedButton(
          onPressed: _saving ? null : _save,
          style: ElevatedButton.styleFrom(
            backgroundColor: _blue,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          child: _saving
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('Save Attendance', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, letterSpacing: 0.2)),
        ),
      ),
    );
  }
}
