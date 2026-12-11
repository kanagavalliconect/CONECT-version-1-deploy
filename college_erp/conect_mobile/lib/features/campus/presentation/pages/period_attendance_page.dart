import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../college_academic/data/models/academic_models.dart';
import '../../../college_academic/presentation/providers/college_academic_provider.dart';
import '../../../attendance/data/attendance_models.dart';
import '../../../attendance/presentation/attendance_providers.dart';
import '../../data/timetable/timetable_repository.dart';
import '../../data/timetable/timetable_models.dart';

class PeriodAttendancePage extends ConsumerStatefulWidget {
  final String? collegeId;
  const PeriodAttendancePage({super.key, this.collegeId});

  @override
  ConsumerState<PeriodAttendancePage> createState() => _PeriodAttendancePageState();
}

class _PeriodAttendancePageState extends ConsumerState<PeriodAttendancePage> {
  static const _blue = Color(0xFF1E3A8A);
  final _timetableRepo = TimetableRepository();

  String? _collegeId;
  bool _loading = false;
  bool _saving = false;
  bool _selectAllPresent = false;

  List<CourseOffering> _offerings = [];
  CourseOffering? _offering;
  List<Semester> _semesters = [];
  Semester? _semester;
  List<TimetableSubjectModel> _subjects = [];
  String? _subjectId;
  int _periodsPerDay = 7;
  int _period = 1;
  DateTime _date = DateTime.now();

  // Timetable for the selected offering+semester (so the admin can see which
  // subject runs in which period on the selected day).
  List<TimetableEntryModel> _entries = [];
  String _startTime = '09:00';
  int _periodDuration = 50;

  static const List<String> _dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  final List<AttendanceRosterEntry> _roster = [];
  final Map<String, String> _status = {};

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

  String _ordinal(int n) {
    if (n % 100 >= 11 && n % 100 <= 13) return '${n}th';
    switch (n % 10) {
      case 1:
        return '${n}st';
      case 2:
        return '${n}nd';
      case 3:
        return '${n}rd';
      default:
        return '${n}th';
    }
  }

  String _dayName(DateTime d) => _dayNames[d.weekday - 1];

  List<TimetableEntryModel> get _dayEntries =>
      _entries.where((e) => e.dayOfWeek == _dayName(_date)).toList();

  TimetableEntryModel? _entryForPeriod(int p) {
    for (final e in _dayEntries) {
      if (e.period == p) return e;
    }
    return null;
  }

  String _timeForPeriod(int p) {
    final parts = _startTime.split(':');
    final h = int.tryParse(parts.isNotEmpty ? parts[0] : '9') ?? 9;
    final m = int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0;
    final start = h * 60 + m + (p - 1) * _periodDuration;
    final end = start + _periodDuration;
    String fmt(int mins) {
      final hh = (mins ~/ 60) % 24;
      final mm = mins % 60;
      final ampm = hh < 12 ? 'AM' : 'PM';
      final h12 = hh % 12 == 0 ? 12 : hh % 12;
      return '$h12:${mm.toString().padLeft(2, '0')} $ampm';
    }
    return '${fmt(start)} – ${fmt(end)}';
  }

  Future<void> _selectPeriod(int p) async {
    final entry = _entryForPeriod(p);
    setState(() {
      _period = p;
      if (entry != null) _subjectId = entry.subjectId;
    });
    await _loadRoster();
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
    if (_semester != null) await _loadAcademic();
  }

  Future<void> _loadAcademic() async {
    if (_offering == null || _semester == null) return;
    try {
      final results = await Future.wait([
        _timetableRepo.getSubjects(collegeId: _collegeId!, offeringId: _offering!.id, semesterId: _semester!.id),
        _timetableRepo.getConfig(collegeId: _collegeId!, offeringId: _offering!.id, semesterId: _semester!.id),
        _timetableRepo.getTimetable(collegeId: _collegeId!, offeringId: _offering!.id, semesterId: _semester!.id),
      ]);
      if (!mounted) return;
      final subjects = results[0] as List<TimetableSubjectModel>;
      final config = results[1] as TimetableConfigModel;
      final entries = results[2] as List<TimetableEntryModel>;
      setState(() {
        _subjects = subjects;
        _entries = entries;
        _startTime = config.startTime;
        _periodDuration = config.periodDuration;
        _periodsPerDay = config.periodsPerDay;
        _period = _period.clamp(1, _periodsPerDay);
        _subjectId = _subjectId != null && subjects.any((s) => s.subjectId == _subjectId)
            ? _subjectId
            : (subjects.isNotEmpty ? subjects.first.subjectId : null);
      });
      await _loadRoster();
    } catch (e) {
      _toast('Failed: $e', AppColors.danger);
    }
  }

  Future<void> _loadRoster() async {
    if (_offering == null || _semester == null || _subjectId == null) {
      setState(() { _roster.clear(); _status.clear(); });
      return;
    }
    setState(() => _loading = true);
    try {
      final repo = ref.read(attendanceRepositoryProvider);
      final list = await repo.getPeriod(
        collegeId: _collegeId!,
        courseOfferingId: _offering!.id,
        semesterId: _semester!.id,
        subjectId: _subjectId!,
        date: _fmtDate(_date),
        period: _period,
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
      setState(() {
        _date = picked;
        // Keep the selected period aligned with the timetable on the new day.
        final entry = _entryForPeriod(_period);
        if (entry != null) _subjectId = entry.subjectId;
      });
      await _loadRoster();
    }
  }

  Future<void> _save() async {
    if (_offering == null || _semester == null || _subjectId == null) return;
    final records = <Map<String, dynamic>>[];
    _status.forEach((studentId, status) {
      if (status.isNotEmpty) records.add({'studentId': studentId, 'status': status});
    });
    if (records.isEmpty) {
      _toast('Mark at least one student', AppColors.danger);
      return;
    }
    setState(() => _saving = true);
    try {
      final repo = ref.read(attendanceRepositoryProvider);
      await repo.markPeriod(
        collegeId: _collegeId!,
        courseOfferingId: _offering!.id,
        semesterId: _semester!.id,
        subjectId: _subjectId!,
        date: _fmtDate(_date),
        period: _period,
        records: records,
      );
      _toast('Period attendance saved', const Color(0xFF2E9E5B));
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
        title: const Text('Period-wise Attendance',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18, letterSpacing: -0.4)),
      ),
      body: _collegeId == null || _collegeId!.isEmpty
          ? Center(child: Text('No college context', style: TextStyle(color: AppColors.textMuted)))
          : Column(
              children: [
                _filterCard(),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      const Icon(Icons.view_timeline_rounded, size: 16, color: AppColors.primary),
                      const SizedBox(width: 6),
                      Text('${_dayName(_date)} Schedule',
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: Color(0xFF24151B))),
                      const Spacer(),
                      Text('Tap a period to mark',
                          style: TextStyle(fontSize: 11, color: const Color(0xFF9C8A90), fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                _periodSelector(),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      Text('Mark Attendance (${_roster.length})', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: Color(0xFF24151B))),
                      const Spacer(),
                      InkWell(
                        onTap: _roster.isEmpty ? null : _toggleAll,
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
                ),
                const SizedBox(height: 8),
                Expanded(child: _loading ? const Center(child: CircularProgressIndicator()) : _rosterList()),
                const SizedBox(height: 12),
                _saveButton(),
                const SizedBox(height: 16),
              ],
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
              Expanded(child: _dropdownBox('Course / Offering', _offering == null ? 'Select' : _offeringShort(_offering!), _offerings.map((o) => DropdownMenuItem(value: o, child: Text(_offeringShort(o), overflow: TextOverflow.ellipsis))).toList(), _offering, (v) async {
                setState(() { _offering = v; _semesters = []; _semester = null; _subjects = []; _subjectId = null; _roster.clear(); _status.clear(); });
                if (v != null) await _loadSemesters(v);
              })),
              const SizedBox(width: 12),
              Expanded(child: _dropdownBox('Semester', _semester?.name ?? 'Select', _semesters.map((s) => DropdownMenuItem(value: s, child: Text(s.name, overflow: TextOverflow.ellipsis))).toList(), _semester, (v) async {
                setState(() => _semester = v);
                if (v != null) await _loadAcademic();
              })),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _dropdownBox('Subject', _subjectLabel(), _subjects.map((s) => DropdownMenuItem(value: s.subjectId, child: Text('${s.name} (${s.code})', overflow: TextOverflow.ellipsis))).toList(), _subjectId, (v) async {
                setState(() => _subjectId = v);
                if (v != null) {
                  for (final e in _dayEntries) {
                    if (e.subjectId == v) {
                      setState(() => _period = e.period);
                      break;
                    }
                  }
                }
                await _loadRoster();
              })),
              const SizedBox(width: 12),
              Expanded(
                child: InkWell(
                  onTap: _pickDate,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Date', style: TextStyle(fontSize: 11, color: Color(0xFF9C8A90), fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF5F7FA),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.today_rounded, size: 16, color: AppColors.primary),
                            const SizedBox(width: 8),
                            Expanded(child: Text(_fmtDisplay(_date), overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: Color(0xFF24151B)))),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _offeringShort(CourseOffering o) {
    final code = o.courseCode.isNotEmpty ? o.courseCode : o.courseName;
    return '$code • ${o.yearLabel}';
  }

  String _subjectLabel() {
    if (_subjectId == null) return 'Select';
    final s = _subjects.firstWhere((e) => e.subjectId == _subjectId, orElse: () => TimetableSubjectModel(subjectId: '', name: '', code: ''));
    return '${s.name} (${s.code})';
  }

  Widget _dropdownBox<T>(String label, String hint, List<DropdownMenuItem<T>> items, T? selected, ValueChanged<T?> onChanged) {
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
              hint: Text(hint, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFF24151B))),
              items: items,
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }

  Widget _periodSelector() {
    return SizedBox(
      height: 104,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _periodsPerDay,
        itemBuilder: (_, i) {
          final p = i + 1;
          final selected = _period == p;
          final entry = _entryForPeriod(p);
          return GestureDetector(
            onTap: () => _selectPeriod(p),
            child: Container(
              margin: const EdgeInsets.only(right: 10),
              width: 138,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: selected ? _blue : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: selected ? _blue : AppColors.border, width: selected ? 2 : 1),
                boxShadow: selected
                    ? [BoxShadow(color: _blue.withOpacity(0.25), blurRadius: 10, offset: const Offset(0, 4))]
                    : null,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      Text(_ordinal(p),
                          style: TextStyle(color: selected ? Colors.white : _blue, fontWeight: FontWeight.w900, fontSize: 14)),
                      const Spacer(),
                      Icon(
                        entry != null ? Icons.event_available_rounded : Icons.event_busy_rounded,
                        size: 15,
                        color: selected
                            ? Colors.white
                            : (entry != null ? const Color(0xFF10B981) : const Color(0xFF9C8A90)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    entry != null ? (entry.subjectName ?? entry.subjectCode ?? 'Subject') : 'No class',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected ? Colors.white : const Color(0xFF1F2937),
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _timeForPeriod(p),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected ? Colors.white70 : const Color(0xFF9C8A90),
                      fontSize: 9.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (entry != null && entry.staffName != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      entry.staffName!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selected ? Colors.white70 : const Color(0xFF6B7280),
                        fontSize: 9.5,
                        fontWeight: FontWeight.w500,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _rosterList() {
    if (_subjectId == null) {
      return const Center(child: Text('Assign subjects to this semester first', style: TextStyle(color: Color(0xFF9C8A90))));
    }
    if (_roster.isEmpty) {
      return const Center(child: Text('No students enrolled in this class', style: TextStyle(color: Color(0xFF9C8A90))));
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16),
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
      onTap: () => setState(() => _status[studentId] = status),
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
      padding: const EdgeInsets.symmetric(horizontal: 16),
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
              : const Text('Save Period Attendance', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, letterSpacing: 0.2)),
        ),
      ),
    );
  }
}
