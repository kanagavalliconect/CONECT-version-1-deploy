import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../attendance/data/attendance_models.dart';
import '../../../staff/data/models/staff_model.dart';
import '../../data/repositories/teacher_workspace.dart';
import '../providers/teacher_workspace_provider.dart';

/// Lets a teacher mark period-wise attendance for one of their OWN classes.
///
/// Rules (real data, from the timetable):
///  • The class dropdown only lists subjects assigned to this teacher.
///  • The period dropdown only lists the periods in which THIS subject is
///    actually scheduled for the selected day — a teacher can never pick an
///    unscheduled period or another teacher's period.
///  • If the selected date is in the past and that scheduled period was never
///    marked, it is treated as MISSED and marking is blocked.
class TeacherTakeAttendancePage extends ConsumerStatefulWidget {
  const TeacherTakeAttendancePage({super.key});

  @override
  ConsumerState<TeacherTakeAttendancePage> createState() =>
      _TeacherTakeAttendancePageState();
}

class _TeacherTakeAttendancePageState
    extends ConsumerState<TeacherTakeAttendancePage> {
  final List<TeachingAssignmentModel> _assignments = [];
  int? _selected;
  DateTime _date = DateTime.now();
  int _period = 1;

  /// Periods (within the selected day) where this teacher's subject is scheduled.
  List<int> _scheduledPeriods = [];

  List<AttendanceRosterEntry>? _roster;
  final Map<String, String> _status = {};
  bool _initLoading = true;
  bool _loadingRoster = false;
  bool _saving = false;
  bool _dirty = false;
  String? _error;
  String? _notifiedKey;
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String? get _collegeId => ref.read(authProvider).user?.collegeId;

  TeachingAssignmentModel? get _selectedAssignment =>
      _selected == null ? null : _assignments[_selected!];

  TeacherWorkspace get _ws => ref.read(teacherWorkspaceProvider);

  /// True when the selected date is before today (a past session).
  bool get _isPastDate {
    final now = DateTime.now();
    final d = DateTime(_date.year, _date.month, _date.day);
    final t = DateTime(now.year, now.month, now.day);
    return d.isBefore(t);
  }

  /// A scheduled period in the past that has no saved attendance = missed.
  bool get _isMissed => _isPastDate &&
      _roster != null &&
      _roster!.isNotEmpty &&
      !_roster!.any((r) => r.marked);

  /// The selected period already has saved attendance → locked (read-only).
  bool get _alreadyMarked =>
      _roster != null && _roster!.isNotEmpty && _roster!.every((r) => r.marked);

  /// Any reason the period cannot be edited right now.
  bool get _locked => _alreadyMarked || _isMissed;

  bool get _canMark =>
      _selectedAssignment != null &&
      _scheduledPeriods.contains(_period) &&
      !_locked &&
      _roster != null &&
      _roster!.isNotEmpty;

  String get _periodKey =>
      '${_selectedAssignment?.subjectId}_${_fmtDate(_date)}_$_period';

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final staffId = ref.read(authProvider).user?.staffId;
    if (staffId == null || staffId.isEmpty) {
      setState(() {
        _initLoading = false;
        _error = 'No staff profile is linked to this account.';
      });
      return;
    }
    try {
      final list = await _ws.loadAssignments(staffId);
      if (!mounted) return;
      setState(() {
        _assignments
          ..clear()
          ..addAll(list);
        _initLoading = false;
        _selected = list.isEmpty ? null : 0;
      });
      if (list.isNotEmpty) await _reload();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _initLoading = false;
        _error = '$e';
      });
    }
  }

  String _dayShort(DateTime d) => DayNames.short[d.weekday - 1];

  Future<void> _reload() async {
    final a = _selectedAssignment;
    final collegeId = _collegeId;
    if (a == null || collegeId == null) return;
    setState(() {
      _loadingRoster = true;
      _roster = null;
      _scheduledPeriods = [];
      _error = null;
    });
    try {
      final cfg = await _ws.loadConfig(
        collegeId: collegeId,
        offeringId: a.courseOfferingId,
        semesterId: a.semesterId,
      );

      // Which periods is the SELECTED SUBJECT scheduled for on the selected
      // day, for THIS teacher? A teacher may teach several subjects in the
      // same class (e.g. Eng. Graphics on periods 2,4 and another subject on
      // 1,3) — so the period list must be scoped to the chosen subject, not
      // every period the teacher teaches in that class.
      final entries = await _ws.loadTimetable(
        collegeId: collegeId,
        offeringId: a.courseOfferingId,
        semesterId: a.semesterId,
      );
      final day = _dayShort(_date);
      final staffId = ref.read(authProvider).user?.staffId;
      final periods = <int>[];
      for (final e in entries) {
        if (e.dayOfWeek != day) continue;
        if (e.subjectId != a.subjectId) continue;
        // Exclude slots explicitly assigned to a different teacher.
        if (e.staffId != null && staffId != null && e.staffId != staffId) {
          continue;
        }
        periods.add(e.period);
      }
      periods.sort();

      // Keep the selected period only if it is actually scheduled today.
      var period = _period;
      if (!periods.contains(period)) {
        period = periods.isNotEmpty ? periods.first : 1;
      }
      if (period < 1 || period > cfg.periodsPerDay) {
        period = cfg.periodsPerDay.clamp(1, cfg.periodsPerDay);
      }

      List<AttendanceRosterEntry>? roster;
      if (periods.isNotEmpty) {
        roster = await _ws.loadPeriodRoster(
          collegeId: collegeId,
          courseOfferingId: a.courseOfferingId,
          semesterId: a.semesterId,
          subjectId: a.subjectId,
          date: _fmtDate(_date),
          period: period,
        );
      }

      if (!mounted) return;
      setState(() {
        _period = period;
        _scheduledPeriods = periods;
        _roster = roster;
        _dirty = false;
        _status
          ..clear()
          ..addAll({
            for (final r in roster ?? const <AttendanceRosterEntry>[])
              r.studentId: (r.status ?? 'PRESENT')
          });
        _loadingRoster = false;
      });

      // One-time popup when the selected period is already marked.
      if (_alreadyMarked && _notifiedKey != _periodKey) {
        _notifiedKey = _periodKey;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text(
                  'This period is already marked and is now read-only.'),
              backgroundColor: AppColors.success,
              behavior: SnackBarBehavior.floating,
            ),
          );
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingRoster = false;
        _roster = null;
        _error = '$e';
      });
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime.now().subtract(const Duration(days: 90)),
      lastDate: DateTime.now(),
    );
    if (picked != null && mounted) {
      setState(() => _date = picked);
      await _reload();
    }
  }

  Future<void> _save() async {
    if (!_canMark) return;
    final a = _selectedAssignment;
    final collegeId = _collegeId;
    final roster = _roster;
    if (a == null || collegeId == null || roster == null) return;
    setState(() => _saving = true);
    try {
      final records = roster
          .map((r) => {
                'studentId': r.studentId,
                'status': _status[r.studentId] ?? 'PRESENT',
              })
          .toList();
      await _ws.savePeriod(
        collegeId: collegeId,
        courseOfferingId: a.courseOfferingId,
        semesterId: a.semesterId,
        subjectId: a.subjectId,
        date: _fmtDate(_date),
        period: _period,
        records: records,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Attendance saved · Period $_period'),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
      setState(() => _dirty = false);
      // Reload so the period now shows as locked (already marked).
      await _reload();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Save failed: $e'),
          backgroundColor: AppColors.danger,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _markAll(String status) async {
    final roster = _roster;
    if (roster == null || !_canMark) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(status == 'PRESENT' ? 'Mark all Present?' : 'Mark all Absent?',
            style: const TextStyle(fontWeight: FontWeight.w800)),
        content: Text(
            'This will set all ${roster.length} students to '
            '${status == 'PRESENT' ? 'Present' : 'Absent'}. You can still change '
            'individual students before saving.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel',
                style: TextStyle(color: AppColors.textMuted)),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: status == 'PRESENT'
                  ? AppColors.success
                  : AppColors.danger,
              foregroundColor: Colors.white,
            ),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() {
      for (final r in roster) {
        _status[r.studentId] = status;
      }
      _dirty = true;
    });
  }

  Future<bool> _confirmLeave() async {
    if (!_dirty) return true;
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Unsaved changes',
            style: TextStyle(fontWeight: FontWeight.w800)),
        content: const Text(
            'You have unsaved attendance changes. Leave without saving?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Stay'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    return leave ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final collegeId = _collegeId;
    final showBar = !_initLoading &&
        (collegeId != null) &&
        _roster != null &&
        _roster!.isNotEmpty &&
        _scheduledPeriods.isNotEmpty &&
        !_isMissed;
    return WillPopScope(
      onWillPop: _confirmLeave,
      child: Scaffold(
        backgroundColor: AppColors.surfaceAlt,
        appBar: AppBar(
          elevation: 0,
          scrolledUnderElevation: 0,
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.textOnPrimary,
          title: const Text('Take Attendance',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        ),
        bottomNavigationBar: showBar ? _saveBar() : null,
        body: SafeArea(
          child: _initLoading
              ? const Center(
                  child: CircularProgressIndicator(color: AppColors.primary))
              : (_assignments.isEmpty || collegeId == null)
                  ? _emptyState()
                  : _buildContent(),
        ),
      ),
    );
  }

  /// Sticky bottom bar: status + Save (or a locked indicator).
  Widget _saveBar() {
    final locked = _locked;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(
            locked
                ? (_alreadyMarked
                    ? Icons.lock_rounded
                    : Icons.history_toggle_off_rounded)
                : (_dirty ? Icons.edit_rounded : Icons.info_outline_rounded),
            size: 20,
            color: locked
                ? (_alreadyMarked ? AppColors.success : AppColors.danger)
                : (_dirty ? AppColors.warning : AppColors.textMuted),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _alreadyMarked
                  ? 'Already marked · read-only'
                  : _isMissed
                      ? 'Missed · cannot mark'
                      : _dirty
                          ? 'Unsaved changes'
                          : 'Not marked yet',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: locked
                    ? (_alreadyMarked ? AppColors.success : AppColors.danger)
                    : (_dirty ? AppColors.warning : AppColors.textMuted),
              ),
            ),
          ),
          FilledButton.icon(
            onPressed: (_saving || !_canMark) ? null : _save,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.textOnPrimary,
              disabledBackgroundColor: AppColors.border,
              disabledForegroundColor: AppColors.textMuted,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              shape:
                  RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            icon: _saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : Icon(_alreadyMarked
                    ? Icons.lock_rounded
                    : Icons.save_rounded, size: 18),
            label: Text(
                _saving ? 'Saving…' : (_alreadyMarked ? 'Locked' : 'Save'),
                style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    return ListView(
      padding: EdgeInsets.fromLTRB(
        18, 16, 18, 16 + MediaQuery.of(context).padding.bottom,
      ),
      children: [
        _assignmentPicker(),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _dateField()),
            const SizedBox(width: 12),
            Expanded(child: _periodField()),
          ],
        ),
        const SizedBox(height: 16),
        if (_loadingRoster)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(
                child: CircularProgressIndicator(color: AppColors.primary)),
          )
        else if (_error != null && _roster == null)
          _emptyState(title: 'Could not load roster', subtitle: _error!)
        else if (_scheduledPeriods.isEmpty)
          _notice(
            icon: Icons.event_busy_rounded,
            color: AppColors.warning,
            title: 'No class scheduled',
            message:
                'This subject is not scheduled on ${_fmtDate(_date)} (${_dayShort(_date)}). You can only mark attendance for your scheduled periods.',
          )
        else if (_isMissed)
          _notice(
            icon: Icons.history_toggle_off_rounded,
            color: AppColors.danger,
            title: 'Attendance missed',
            message:
                'Period $_period on ${_fmtDate(_date)} was not marked. Past periods cannot be marked retroactively.',
          )
        else
          _rosterView(),
      ],
    );
  }

  Widget _assignmentPicker() {
    final a = _selectedAssignment;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('My Class',
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppColors.textMuted)),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<int>(
              isExpanded: true,
              value: _selected,
              borderRadius: BorderRadius.circular(14),
              icon: const Icon(Icons.expand_more_rounded),
              items: [
                for (var i = 0; i < _assignments.length; i++)
                  DropdownMenuItem<int>(
                    value: i,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        '${_assignments[i].subjectName} · Y${_assignments[i].yearOfStudy} · ${_assignments[i].semesterName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary),
                      ),
                    ),
                  ),
              ],
              onChanged: (v) {
                if (v == null) return;
                setState(() {
                  _selected = v;
                  _period = 1;
                });
                _reload();
              },
            ),
          ),
        ),
        if (a != null) ...[
          const SizedBox(height: 6),
          Text(a.subjectCode,
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMuted)),
        ],
      ],
    );
  }

  Widget _dateField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Date',
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppColors.textMuted)),
        const SizedBox(height: 6),
        InkWell(
          onTap: _pickDate,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                const Icon(Icons.calendar_today_rounded,
                    size: 18, color: AppColors.primary),
                const SizedBox(width: 8),
                Text(_fmtDate(_date),
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _periodField() {
    final periods = _scheduledPeriods;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Period',
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppColors.textMuted)),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: DropdownButtonHideUnderline(
            child: periods.isEmpty
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
                    child: Text('No scheduled period',
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textMuted)),
                  )
                : DropdownButton<int>(
                    isExpanded: true,
                    value: _period,
                    borderRadius: BorderRadius.circular(14),
                    icon: const Icon(Icons.expand_more_rounded),
                    items: [
                      for (final p in periods)
                        DropdownMenuItem<int>(
                          value: p,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Text('Period $p',
                                style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary)),
                          ),
                        ),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() => _period = v);
                      _reload();
                    },
                  ),
          ),
        ),
      ],
    );
  }

  Widget _notice({
    required IconData icon,
    required Color color,
    required String title,
    required String message,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.35)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 40, color: color),
          const SizedBox(height: 12),
          Text(title,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: color)),
          const SizedBox(height: 6),
          Text(message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textMuted)),
        ],
      ),
    );
  }

  Widget _rosterView() {
    final roster = _roster ?? const [];
    if (roster.isEmpty) {
      return _emptyState(
        title: 'No students',
        subtitle:
            'No students are enrolled in this class for the selected semester.',
      );
    }
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = q.isEmpty
        ? roster
        : roster
            .where((r) =>
                r.name.toLowerCase().contains(q) ||
                (r.rollNumber ?? '').toLowerCase().contains(q))
            .toList();
    return Column(
      children: [
        if (_alreadyMarked) ...[
          _notice(
            icon: Icons.lock_rounded,
            color: AppColors.success,
            title: 'Attendance already marked',
            message:
                'Period $_period on ${_fmtDate(_date)} is locked and read-only. It cannot be marked again.',
          ),
          const SizedBox(height: 12),
        ],
        _searchField(),
        const SizedBox(height: 12),
        if (_canMark)
          Row(
            children: [
              Expanded(
                child:
                    _bulkButton('All Present', 'PRESENT', AppColors.success),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _bulkButton('All Absent', 'ABSENT', AppColors.danger),
              ),
            ],
          ),
        if (_canMark) const SizedBox(height: 12),
        if (filtered.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Text('No matching students',
                style: TextStyle(color: AppColors.textMuted)),
          )
        else
          ...filtered.map(_studentRow),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _searchField() {
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: TextField(
        controller: _searchCtrl,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(
          hintText: 'Search by name or roll number',
          hintStyle: TextStyle(color: AppColors.textMuted, fontSize: 13),
          border: InputBorder.none,
          icon: Icon(Icons.search_rounded,
              size: 20, color: AppColors.textMuted),
        ),
      ),
    );
  }

  Widget _bulkButton(String label, String status, Color color) {
    return InkWell(
      onTap: _canMark ? () => _markAll(status) : null,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: color.withOpacity(_canMark ? 0.10 : 0.04),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(_canMark ? 0.35 : 0.15)),
        ),
        child: Center(
          child: Text(label,
              style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: _canMark ? color : AppColors.textMuted)),
        ),
      ),
    );
  }

  Widget _studentRow(AttendanceRosterEntry entry) {
    final current = _status[entry.studentId] ?? 'PRESENT';
    final locked = _locked;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: locked ? AppColors.border : AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(entry.name,
                    style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary)),
              ),
              if (locked)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.success.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.lock_rounded,
                          size: 12, color: AppColors.success),
                      const SizedBox(width: 3),
                      Text(current,
                          style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.success)),
                    ],
                  ),
                )
              else if (entry.rollNumber != null &&
                  entry.rollNumber!.isNotEmpty)
                Text(entry.rollNumber!,
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textMuted)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _statusChip(entry.studentId, 'PRESENT', 'Present', AppColors.success),
              const SizedBox(width: 8),
              _statusChip(entry.studentId, 'ABSENT', 'Absent', AppColors.danger),
              const SizedBox(width: 8),
              _statusChip(entry.studentId, 'LATE', 'Late', AppColors.warning),
              const SizedBox(width: 8),
              _statusChip(entry.studentId, 'LEAVE', 'Leave', AppColors.accent),
            ],
          ),
          if (!locked && (current == 'LATE' || current == 'LEAVE'))
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('Marked $current',
                  style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted)),
            ),
        ],
      ),
    );
  }

  Widget _statusChip(
      String studentId, String value, String label, Color color) {
    final selected = (_status[studentId] ?? 'PRESENT') == value;
    return Expanded(
      child: InkWell(
        onTap: _canMark
            ? () => setState(() {
                  _status[studentId] = value;
                  _dirty = true;
                })
            : null,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: selected ? color : AppColors.surfaceAlt,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
                color: selected ? color : AppColors.border,
                width: selected ? 1.5 : 1),
          ),
          child: Center(
            child: Text(label,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: selected ? Colors.white : AppColors.textMuted)),
          ),
        ),
      ),
    );
  }

  Widget _emptyState({String? title, String? subtitle}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.how_to_reg_rounded,
                size: 48, color: AppColors.textMuted),
            const SizedBox(height: 14),
            Text(title ?? 'No classes assigned',
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary)),
            const SizedBox(height: 6),
            Text(subtitle ??
                'Your administrator has not assigned any subjects to you yet.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textMuted)),
          ],
        ),
      ),
    );
  }

  String _fmtDate(DateTime d) {
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '${d.year}-$m-$day';
  }
}