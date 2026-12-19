import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../student/data/models/student_model.dart';
import '../../../student/presentation/providers/student_provider.dart';
import '../../../attendance/data/attendance_models.dart';
import '../../../attendance/presentation/attendance_providers.dart';

class StudentAttendancePage extends ConsumerStatefulWidget {
  final String? collegeId;
  final String? studentId;
  const StudentAttendancePage({super.key, this.collegeId, this.studentId});

  @override
  ConsumerState<StudentAttendancePage> createState() => _StudentAttendancePageState();
}

class _StudentAttendancePageState extends ConsumerState<StudentAttendancePage> {
  static const _blue = Color(0xFF2B4C9B);

  String? _collegeId;
  String? _studentId;
  String? _studentName;
  String? _studentRoll;
  String? _studentCode;

  bool _loading = false;
  List<StudentModel> _students = [];
  StudentHistoryModel? _history;
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String get _college =>
      widget.collegeId ?? ref.read(authProvider).user?.collegeId ?? '';

  Future<void> _bootstrap() async {
    _collegeId = _college;
    if (_collegeId == null || _collegeId!.isEmpty) {
      _toast('No college context', AppColors.danger);
      return;
    }
    if (widget.studentId != null) {
      _studentId = widget.studentId;
      await _loadHistory();
      return;
    }
    await _loadStudents();
  }

  Future<void> _loadStudents() async {
    setState(() => _loading = true);
    try {
      final repo = ref.read(studentRepositoryProvider);
      final res = await repo.listStudents(take: 100);
      if (!mounted) return;
      setState(() => _students = res.students);
    } catch (e) {
      _toast('Failed: $e', AppColors.danger);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _selectStudent(StudentModel s) async {
    setState(() {
      _studentId = s.id;
      _studentName = s.name;
      _studentRoll = s.rollNumber;
      _studentCode = s.studentId;
      _history = null;
    });
    await _loadHistory();
  }

  Future<void> _loadHistory() async {
    if (_studentId == null) return;
    setState(() => _loading = true);
    try {
      final repo = ref.read(attendanceRepositoryProvider);
      final h = await repo.getStudentHistory(collegeId: _collegeId!, studentId: _studentId!);
      if (!mounted) return;
      setState(() => _history = h);
    } catch (e) {
      _toast('Failed: $e', AppColors.danger);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _changeStudent() {
    setState(() {
      _studentId = null;
      _history = null;
      _studentName = null;
    });
  }

  void _toast(String msg, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: color, behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isPicker = _studentId == null;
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
        title: const Text('Student Attendance',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 19, letterSpacing: -0.3)),
        actions: [
          if (!isPicker)
            IconButton(
              icon: const Icon(Icons.swap_horiz_rounded, color: Colors.white, size: 22),
              onPressed: _changeStudent,
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : isPicker
                ? _studentPicker()
                : _historyView(),
      ),
    );
  }

  Widget _studentPicker() {
    final q = _searchCtrl.text.toLowerCase();
    final list = _students.where((s) {
      if (q.isEmpty) return true;
      return s.name.toLowerCase().contains(q) ||
          (s.rollNumber ?? '').toLowerCase().contains(q) ||
          s.studentId.toLowerCase().contains(q);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [BoxShadow(color: _blue.withOpacity(0.06), blurRadius: 12, offset: const Offset(0, 4))],
            ),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search student by name or roll no',
                border: InputBorder.none,
                icon: const Icon(Icons.search_rounded, color: Color(0xFF9C8A90)),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, color: Color(0xFF9C8A90)),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() {});
                        },
                      )
                    : null,
              ),
            ),
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? const Center(child: Text('No students found', style: TextStyle(color: Color(0xFF9C8A90))))
                  : ListView.builder(
                   padding: EdgeInsets.fromLTRB(
                     16, 16, 16, 16 + MediaQuery.of(context).padding.bottom,
                   ),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final s = list[i];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: _blue.withOpacity(0.12),
                          child: Text(s.name.trim().isNotEmpty ? s.name.trim()[0].toUpperCase() : '?',
                              style: const TextStyle(color: _blue, fontWeight: FontWeight.w800)),
                        ),
                        title: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                        subtitle: Text('${s.studentId}  •  Roll ${s.rollNumber ?? '-'}',
                            style: const TextStyle(fontSize: 11.5, color: Color(0xFF6B7280))),
                        trailing: const Icon(Icons.chevron_right_rounded, color: Color(0xFF9C8A90)),
                        onTap: () => _selectStudent(s),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _historyView() {
    final h = _history;
    if (h == null) {
      return const Center(child: Text('No data', style: TextStyle(color: Color(0xFF9C8A90))));
    }
    return ListView(
      padding: EdgeInsets.fromLTRB(
        16, 16, 16, 16 + MediaQuery.of(context).padding.bottom,
      ),
      children: [
        _profileCard(h),
        const SizedBox(height: 14),
        _metricsRow(h),
        const SizedBox(height: 18),
        _sectionTitle('Subject-wise (Period) Attendance'),
        const SizedBox(height: 10),
        _subjectBars(h),
        const SizedBox(height: 18),
        _sectionTitle('Recent Daily Attendance'),
        const SizedBox(height: 10),
        _dailyList(h),
      ],
    );
  }

  Widget _profileCard(StudentHistoryModel h) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: _blue.withOpacity(0.08), blurRadius: 18, offset: const Offset(0, 8))],
      ),
      child: Row(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(shape: BoxShape.circle, gradient: const LinearGradient(colors: [Color(0xFF2B4C9B), Color(0xFF6B8AF0)], begin: Alignment.topLeft, end: Alignment.bottomRight)),
            alignment: Alignment.center,
            child: Text(
              (_studentName ?? '?').trim().isNotEmpty ? (_studentName!.trim()[0].toUpperCase()) : '?',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 22),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_studentName ?? '-', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: Color(0xFF1F2937), letterSpacing: -0.3)),
                const SizedBox(height: 3),
                Text('Reg: ${_studentCode ?? '-'}  •  Roll ${_studentRoll ?? '-'}',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280), fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          SizedBox(
            width: 74,
            height: 74,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 74,
                  height: 74,
                  child: CircularProgressIndicator(
                    value: (h.percent / 100).clamp(0.0, 1.0),
                    strokeWidth: 8,
                    backgroundColor: const Color(0xFFE8F5EE),
                    valueColor: const AlwaysStoppedAnimation(Color(0xFF10B981)),
                  ),
                ),
                Text('${h.percent.toStringAsFixed(0)}%', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Color(0xFF10B981))),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _metricsRow(StudentHistoryModel h) {
    final absent = (h.totalDays - h.presentDays).clamp(0, h.totalDays);
    return Row(
      children: [
        _metricCard(Icons.check_circle_rounded, const Color(0xFF10B981), 'Present', '${h.presentDays}'),
        const SizedBox(width: 10),
        _metricCard(Icons.remove_circle_outline_rounded, const Color(0xFFEF4444), 'Absent', '$absent'),
        const SizedBox(width: 10),
        _metricCard(Icons.calendar_today_rounded, _blue, 'Total Days', '${h.totalDays}'),
      ],
    );
  }

  Widget _metricCard(IconData icon, Color color, String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: _blue.withOpacity(0.06), blurRadius: 12, offset: const Offset(0, 4))],
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 6),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: Color(0xFF1F2937))),
            const SizedBox(height: 2),
            Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 10, color: Color(0xFF6B7280), fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String text) => Text(text, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: Color(0xFF1F2937), letterSpacing: -0.2));

  Widget _subjectBars(StudentHistoryModel h) {
    // Group period records by subject
    final Map<String, List<StudentHistoryPeriod>> bySubject = {};
    for (final p in h.period) {
      final key = p.subjectName ?? 'Subject';
      bySubject.putIfAbsent(key, () => []).add(p);
    }
    if (bySubject.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
        child: const Center(child: Text('No period attendance recorded', style: TextStyle(color: Color(0xFF9C8A90)))),
      );
    }
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: _blue.withOpacity(0.06), blurRadius: 14, offset: const Offset(0, 6))],
      ),
      child: Column(
        children: bySubject.entries.map((e) {
          final total = e.value.length;
          final present = e.value.where((p) => p.status == 'PRESENT' || p.status == 'LATE').length;
          final pct = total > 0 ? present / total * 100 : 0;
          final color = pct >= 75 ? const Color(0xFF10B981) : (pct >= 60 ? const Color(0xFFF59E0B) : const Color(0xFFEF4444));
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(e.key, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: Color(0xFF1F2937)))),
                    Text('${pct.toStringAsFixed(0)}%', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: color)),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: (pct / 100).clamp(0.0, 1.0),
                    minHeight: 8,
                    backgroundColor: const Color(0xFFF0F0F2),
                    valueColor: AlwaysStoppedAnimation(color),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _dailyList(StudentHistoryModel h) {
    if (h.daily.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
        child: const Center(child: Text('No daily attendance recorded', style: TextStyle(color: Color(0xFF9C8A90)))),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: _blue.withOpacity(0.06), blurRadius: 14, offset: const Offset(0, 6))],
      ),
      child: Column(
        children: h.daily.map((d) {
          final color = _statusColor(d.status);
          return ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            leading: Icon(Icons.circle, size: 12, color: color),
            title: Text(d.date, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Color(0xFF1F2937))),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(8)),
              child: Text(d.status, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 10, color: color)),
            ),
          );
        }).toList(),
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
}