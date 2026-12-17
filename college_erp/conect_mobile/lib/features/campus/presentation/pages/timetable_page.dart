import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../colleges/data/college_api.dart';
import '../../../colleges/data/college_models.dart';
import '../../../college_academic/data/college_academic_api.dart';
import '../../../college_academic/data/models/academic_models.dart';
import '../../../college_academic/presentation/providers/college_academic_provider.dart';
import '../../data/timetable/timetable_models.dart';
import '../providers/timetable_provider.dart';

// ═════════════════════════════════════════════════════════════════════════════
// TIMETABLE BUILDER — real data (no Room model; room is free text)
// Flow: Select Department → Course → Offering → Semester → set config/days →
//       drag subjects (teacher auto from TeachingAssignment) into day×period →
//       type room → Save (persisted) / auto-loads on open
// ═════════════════════════════════════════════════════════════════════════════

const _kPrimary = AppColors.primary;
const _kBgA = Color(0xFFF6F4F5);
const _kBorder = Color(0xFFE3E7EE);
const _kInk = Color(0xFF1F2937);
const _kMuted = Color(0xFF6B7280);

class _DayDef {
  final String name;
  final String short;
  const _DayDef(this.name, this.short);
}

const _allDays = [
  _DayDef('Monday', 'Mon'),
  _DayDef('Tuesday', 'Tue'),
  _DayDef('Wednesday', 'Wed'),
  _DayDef('Thursday', 'Thu'),
  _DayDef('Friday', 'Fri'),
  _DayDef('Saturday', 'Sat'),
  _DayDef('Sunday', 'Sun'),
];

class _Period {
  final String name;
  final String start;
  final String end;
  final bool isBreak;
  const _Period(this.name, this.start, this.end, {this.isBreak = false});
}

class _PlacedCell {
  final String subjectId;
  final String name;
  final String code;
  final String? staffId;
  final String? staffName;
  String room;
  _PlacedCell({
    required this.subjectId,
    required this.name,
    required this.code,
    this.staffId,
    this.staffName,
    this.room = '',
  });
}

class TimetablePage extends ConsumerStatefulWidget {
  final String? collegeId;
  const TimetablePage({super.key, this.collegeId});

  @override
  ConsumerState<TimetablePage> createState() => _TimetablePageState();
}

class _TimetablePageState extends ConsumerState<TimetablePage> {
  String? _collegeId;
  bool _loading = true;
  bool _saving = false;

  // College picker (super admin has no collegeId on the token)
  List<CollegeListItem> _colleges = [];
  String _collegeName = '';

  // Selectors
  List<Department> _departments = [];
  Department? _dept;
  List<Course> _courses = [];
  Course? _course;
  List<CourseOffering> _offerings = [];
  CourseOffering? _offering;
  List<Semester> _semesters = [];
  Semester? _semester;

  // Config
  int _periodsPerDay = 7;
  int _periodDuration = 50;
  String _startTime = '09:00';
  bool _showBreaks = true;
  final Set<String> _enabledDays = {'Mon', 'Tue', 'Wed', 'Thu', 'Fri'};

  // Data
  List<TimetableSubjectModel> _subjects = [];
  final Map<String, _PlacedCell> _placed = {};
  String? _selectedSubject;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    var cid = (widget.collegeId != null && widget.collegeId!.isNotEmpty)
        ? widget.collegeId
        : ref.read(authProvider).user?.collegeId;
    cid = (cid != null && cid.isNotEmpty) ? cid : null;
    _collegeId = cid;
    if (_collegeId == null) {
      // No college on the token (e.g. super admin) — load colleges and pick one,
      // preferring a college that actually has course offerings.
      try {
        final list = await CollegeApi.instance.list().catchError((_) => <CollegeListItem>[]);
        _colleges = list;
        if (list.isNotEmpty) {
          CollegeListItem chosen = list.first;
          for (final c in list) {
            try {
              final offs = await CollegeAcademicApi.instance.listCourseOfferings(c.id);
              if (offs.isNotEmpty) {
                chosen = c;
                break;
              }
            } catch (_) {}
          }
          _collegeId = chosen.id;
          _collegeName = chosen.name;
        }
      } catch (_) {}
    } else {
      // Resolve a friendly name for the header/picker.
      try {
        final me = await CollegeApi.instance.me().catchError((_) => <String, dynamic>{});
        if (me['id']?.toString() == _collegeId) {
          _collegeName = me['name']?.toString() ?? '';
        }
      } catch (_) {}
    }
    if (_collegeId == null) {
      setState(() => _loading = false);
      return;
    }
    await _loadAcademic();
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadAcademic() async {
    if (_collegeId == null) return;
    final academic = ref.read(collegeAcademicProvider.notifier);
    try {
      await academic.loadDepartments(_collegeId!);
      _departments = academic.departments;
      await academic.loadCourses(_collegeId!);
      _courses = academic.courses;
      await academic.loadOfferings(_collegeId!);
      _offerings = academic.offerings;
    } catch (_) {}
  }

  Future<void> _onCollege(CollegeListItem? c) async {
    if (c == null) return;
    setState(() {
      _collegeId = c.id;
      _collegeName = c.name;
      _dept = null;
      _course = null;
      _offering = null;
      _semester = null;
      _courses = [];
      _semesters = [];
      _subjects = [];
      _placed.clear();
      _loading = true;
    });
    await _loadAcademic();
    if (mounted) setState(() => _loading = false);
  }

  // ── Selection handlers ──
  void _onDept(Department? d) {
    setState(() {
      _dept = d;
      _course = null;
      _offering = null;
      _semester = null;
      _courses = [];
      _semesters = [];
      _subjects = [];
      _placed.clear();
    });
    // NOTE: do NOT clear _offerings here — the full college offering list is
    // loaded once in _load() and filtered client-side by _courseOfferings.
    if (d == null || _collegeId == null) return;
    ref.read(collegeAcademicProvider.notifier).loadCourses(_collegeId!, departmentId: d.id).then((_) {
      if (mounted) setState(() => _courses = ref.read(collegeAcademicProvider.notifier).courses);
    });
  }

  void _onCourse(Course? c) {
    setState(() {
      _course = c;
      _offering = null;
      _semester = null;
      _semesters = [];
      _subjects = [];
      _placed.clear();
    });
  }

  void _onOffering(CourseOffering? o) {
    setState(() {
      _offering = o;
      _semester = null;
      _semesters = [];
      _subjects = [];
      _placed.clear();
    });
    if (o == null || _collegeId == null) return;
    ref.read(collegeAcademicProvider.notifier).loadSemesters(_collegeId!, courseOfferingId: o.id).then((_) {
      if (mounted) setState(() => _semesters = ref.read(collegeAcademicProvider.notifier).semesters);
    });
  }

  Future<void> _onSemester(Semester? s) async {
    setState(() {
      _semester = s;
      _subjects = [];
      _placed.clear();
    });
    if (s == null || _offering == null || _collegeId == null) return;
    await _loadSemesterData();
  }

  Future<void> _loadSemesterData() async {
    if (_offering == null || _semester == null || _collegeId == null) return;
    final repo = ref.read(timetableRepositoryProvider);
    final offeringId = _offering!.id;
    final semesterId = _semester!.id;
    try {
      final cfg = await repo.getConfig(
          collegeId: _collegeId!, offeringId: offeringId, semesterId: semesterId);
      final subs = await repo.getSubjects(
          collegeId: _collegeId!, offeringId: offeringId, semesterId: semesterId);
      final entries = await repo.getTimetable(
          collegeId: _collegeId!, offeringId: offeringId, semesterId: semesterId);

      final subById = {for (final s in subs) s.subjectId: s};
      final newPlaced = <String, _PlacedCell>{};
      for (final e in entries) {
        final sub = subById[e.subjectId];
        newPlaced['${e.dayOfWeek}|${e.period}'] = _PlacedCell(
          subjectId: e.subjectId,
          name: sub?.name ?? e.subjectName ?? e.subjectCode ?? '',
          code: sub?.code ?? e.subjectCode ?? '',
          staffId: e.staffId,
          staffName: e.staffName,
          room: e.room ?? '',
        );
      }

      if (mounted) {
        setState(() {
          _periodsPerDay = cfg.periodsPerDay;
          _periodDuration = cfg.periodDuration;
          _startTime = cfg.startTime;
          _showBreaks = cfg.showBreaks;
          _enabledDays
            ..clear()
            ..addAll(cfg.workingDays);
          _subjects = subs;
          _placed
            ..clear()
            ..addAll(newPlaced);
        });
      }
    } catch (e) {
      if (mounted) _toast('Failed to load: $e', const Color(0xFFEF4444));
    }
  }

  // ── Periods ──
  List<_Period> get _periods {
    final out = <_Period>[];
    int h = int.tryParse(_startTime.split(':')[0]) ?? 9;
    int m = int.tryParse(_startTime.split(':')[1]) ?? 0;
    for (int i = 1; i <= _periodsPerDay; i++) {
      final sh = h.toString().padLeft(2, '0');
      final sm = m.toString().padLeft(2, '0');
      final total = m + _periodDuration;
      final eh = (h + total ~/ 60);
      final em = total % 60;
      out.add(_Period('P$i', '$sh:$sm',
          '${eh.toString().padLeft(2, '0')}:${em.toString().padLeft(2, '0')}'));
      h = eh;
      m = em;
      if (_showBreaks && (i == 2 || i == 4)) {
        final bEnd = m + (i == 2 ? 15 : 40);
        out.add(_Period(i == 2 ? 'Break' : 'Lunch', '$h:${m.toString().padLeft(2, '0')}',
            '${(h + bEnd ~/ 60).toString().padLeft(2, '0')}:${(bEnd % 60).toString().padLeft(2, '0')}',
            isBreak: true));
        h = h + bEnd ~/ 60;
        m = bEnd % 60;
      }
    }
    return out;
  }

  List<_DayDef> get _activeDays =>
      _allDays.where((d) => _enabledDays.contains(d.short)).toList();

  List<CourseOffering> get _courseOfferings =>
      _offerings.where((o) => _course == null || o.courseId == _course!.id).toList();

  String _offeringLabel(CourseOffering o) =>
      _course == null ? '${o.courseCode.isNotEmpty ? o.courseCode : o.courseName} • ${o.yearLabel}' : o.yearLabel;

  String _slotKey(String day, String period) => '$day|$period';

  // Period names render as 'P1'..'P12' but the backend stores the period as an
  // integer. Convert a name to its number string so keys/serialization line up.
  String _periodNum(String period) {
    final digits = period.replaceAll(RegExp(r'[^0-9]'), '');
    return digits.isEmpty ? period : digits;
  }

  // ── Placement ──
  void _placeSubject(String day, String period, String subjectId) {
    final sub = _subjects.where((s) => s.subjectId == subjectId).firstOrNull;
    if (sub == null) return;
    setState(() {
      _placed[_slotKey(day, _periodNum(period))] = _PlacedCell(
        subjectId: sub.subjectId,
        name: sub.name,
        code: sub.code,
        staffId: sub.staffId,
        staffName: sub.staffName,
        room: '',
      );
    });
    final teacher = sub.staffName;
    _toast(teacher != null
        ? '${sub.name} → $teacher ($day $period)'
        : '${sub.name} ($day $period) — no teacher assigned', const Color(0xFF2E9E5B));
  }

  void _removeSlot(String day, String period) {
    setState(() => _placed.remove(_slotKey(day, _periodNum(period))));
  }

  void _editRoom(String day, String period) {
    final cell = _placed[_slotKey(day, _periodNum(period))];
    if (cell == null) return;
    final ctrl = TextEditingController(text: cell.room);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(cell.name,
            style: const TextStyle(
                fontWeight: FontWeight.w800, fontSize: 16, color: _kPrimary)),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            labelText: 'Room (optional)',
            hintText: 'e.g. 204 / Lab-1',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              setState(() => _placed[_slotKey(day, _periodNum(period))]?.room = '');
              Navigator.pop(ctx);
            },
            child: const Text('Clear', style: TextStyle(color: _kMuted)),
          ),
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              setState(() => _placed[_slotKey(day, _periodNum(period))]?.room = ctrl.text.trim());
              Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(backgroundColor: _kPrimary, elevation: 0),
            child: const Text('Set', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _saveTimetable() async {
    if (_offering == null || _semester == null || _collegeId == null) {
      _toast('Select class (offering + semester) first', const Color(0xFFEF4444));
      return;
    }
    setState(() => _saving = true);
    final entries = _placed.entries.map((e) {
      final parts = e.key.split('|');
      final c = e.value;
      return {
        'dayOfWeek': parts[0],
        'period': int.tryParse(parts[1]) ?? 1,
        'subjectId': c.subjectId,
        if (c.staffId != null && c.staffId!.isNotEmpty) 'staffId': c.staffId,
        if (c.room.isNotEmpty) 'room': c.room,
      };
    }).toList();
    try {
      await ref.read(timetableRepositoryProvider).saveTimetable(
            collegeId: _collegeId!,
            offeringId: _offering!.id,
            semesterId: _semester!.id,
            entries: entries,
          );
      _toast('Timetable saved (${entries.length} classes)', const Color(0xFF2E9E5B));
    } catch (e) {
      _toast('Save failed: $e', const Color(0xFFEF4444));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveConfig() async {
    if (_offering == null || _semester == null || _collegeId == null) return;
    try {
      await ref.read(timetableRepositoryProvider).saveConfig(
            collegeId: _collegeId!,
            offeringId: _offering!.id,
            semesterId: _semester!.id,
            periodsPerDay: _periodsPerDay,
            periodDuration: _periodDuration,
            startTime: _startTime,
            showBreaks: _showBreaks,
            workingDays: _enabledDays.toList(),
          );
    } catch (e) {
      _toast('Config save failed: $e', const Color(0xFFEF4444));
    }
  }

  void _toast(String msg, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(msg.contains('failed') || msg.contains('Failed') || msg.contains('Select') || msg.contains('no teacher')
                ? Icons.warning_amber_rounded
                : Icons.check_circle_rounded,
                color: color, size: 18),
            const SizedBox(width: 8),
            Expanded(child: Text(msg, style: const TextStyle(color: Colors.white))),
          ],
        ),
        backgroundColor: const Color(0xFF1F2937),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBgA,
      body: SafeArea(
        child: Column(
          children: [
            _appBar(),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: _kPrimary))
                : _collegeId == null
                    ? _emptyState('No college available',
                        'Create a college first, or open this from a college dashboard.')
                    : _buildContent(),
          ),
          if (_collegeId != null && _offering != null && _semester != null) _bottomBar(),
        ],
      ),
      ),
    );
  }

  Widget _buildContent() {
    return ListView(
      padding: EdgeInsets.fromLTRB(
        12, 12, 12, 12 + MediaQuery.of(context).padding.bottom,
      ),
      children: [
        if (_colleges.length > 1) ...[
          _collegePicker(),
          const SizedBox(height: 12),
        ],
        _classSelector(),
        const SizedBox(height: 12),
        _dayOrderConfig(),
        const SizedBox(height: 12),
        _configRow(),
        const SizedBox(height: 14),
        const _SectionTitle('Drag subjects into the grid'),
        const SizedBox(height: 4),
        const _Subtitle(
            'Drag a subject into the grid, OR tap a subject then tap a cell. Teacher auto-fills.'),
        const SizedBox(height: 10),
        _palette(),
        const SizedBox(height: 16),
        const _SectionTitle('Weekly Grid'),
        const SizedBox(height: 10),
        _grid(),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _appBar() {
    return Container(
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 8,
        left: 8, right: 8, bottom: 12,
      ),
      decoration: const BoxDecoration(
        color: _kPrimary,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(20)),
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_rounded, color: Colors.white, size: 18),
            onPressed: () => Navigator.pop(context),
          ),
          const Expanded(
            child: Text('Timetable Builder',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18, letterSpacing: -0.3)),
          ),
          IconButton(
            icon: const Icon(Icons.tune_rounded, color: Colors.white, size: 22),
            onPressed: _showConfigSheet,
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }

  Widget _collegePicker() {
    return _card(
      child: Row(
        children: [
          const Icon(Icons.account_balance_rounded, size: 20, color: _kPrimary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('College',
                    style: TextStyle(fontSize: 10, color: Color(0xFF9C8A90), fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(
                  _collegeName.isEmpty ? (_colleges.first.name) : _collegeName,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _kInk),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => _showSelectorSheet(
              'College',
              _colleges.map((c) => c.name).toList(),
              _collegeName,
              (name) {
                final picked = _colleges.where((c) => c.name == name).firstOrNull;
                _onCollege(picked);
              },
            ),
            child: const Icon(Icons.keyboard_arrow_down_rounded, color: Color(0xFF9C8A90)),
          ),
        ],
      ),
    );
  }

  Widget _classSelector() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _StepHeader(number: '1', label: 'Select Class'),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _selector('Department', _dept?.name, _departments.map((d) => d.name).toList(), (name) {
                _onDept(_departments.where((d) => d.name == name).firstOrNull);
              })),
              const SizedBox(width: 8),
              Expanded(child: _selector('Course', _course?.name, _courses.map((c) => c.name).toList(), (name) {
                _onCourse(_courses.where((c) => c.name == name).firstOrNull);
              })),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _selector('Offering', _offering != null ? _offeringLabel(_offering!) : null, _courseOfferings.map(_offeringLabel).toList(), (label) {
                _onOffering(_courseOfferings.where((o) => _offeringLabel(o) == label).firstOrNull);
              })),
              const SizedBox(width: 8),
              Expanded(child: _selector('Semester', _semester?.semesterLabel, _semesters.map((s) => s.semesterLabel).toList(), (label) {
                _onSemester(_semesters.where((s) => s.semesterLabel == label).firstOrNull);
              })),
            ],
          ),
          if (!_loading && _courseOfferings.isEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF4E5),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFF0C27B)),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline_rounded, size: 15, color: Color(0xFFB7791F)),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'No course offerings for this college yet. Create one under Academic → Course Offerings (pick a Course + Academic Year), then add Semesters.',
                      style: TextStyle(fontSize: 11, color: Color(0xFF8A5A1A), height: 1.35),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _selector(String label, String? current, List<String> options, ValueChanged<String> onSelect) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 10, color: Color(0xFF9C8A90), fontWeight: FontWeight.w700)),
        const SizedBox(height: 5),
        GestureDetector(
          onTap: options.isEmpty ? null : () => _showSelectorSheet(label, options, current, onSelect),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
            decoration: BoxDecoration(
              color: _kBgA,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _kBorder),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(current ?? (options.isEmpty ? 'None' : 'Select'),
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: current != null ? _kInk : const Color(0xFF9C8A90)),
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                const Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: Color(0xFF9C8A90)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _showSelectorSheet(String label, List<String> options, String? current, ValueChanged<String> onSelect) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text('Select $label', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: _kInk)),
              ),
              ...options.map((opt) => ListTile(
                    title: Text(opt, style: const TextStyle(fontSize: 14, color: _kInk)),
                    trailing: current == opt ? const Icon(Icons.check_circle_rounded, color: _kPrimary) : null,
                    onTap: () { onSelect(opt); Navigator.pop(ctx); },
                  )),
              if (options.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Nothing available yet', style: TextStyle(color: _kMuted)),
                ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dayOrderConfig() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _StepHeader(number: '2', label: 'Day Orders (working days)'),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _allDays.map((d) {
              final enabled = _enabledDays.contains(d.short);
              return GestureDetector(
                onTap: () {
                  setState(() {
                    if (enabled) {
                      _enabledDays.remove(d.short);
                    } else {
                      _enabledDays.add(d.short);
                    }
                  });
                  _saveConfig();
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: enabled ? _kPrimary : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: enabled ? _kPrimary : _kBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (enabled) ...[
                        const Icon(Icons.check_rounded, size: 13, color: Colors.white),
                        const SizedBox(width: 4),
                      ],
                      Text(d.short, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: enabled ? Colors.white : _kMuted)),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _configRow() {
    return GestureDetector(
      onTap: _showConfigSheet,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [BoxShadow(color: _kPrimary.withOpacity(0.06), blurRadius: 12, offset: const Offset(0, 4))],
        ),
        child: Row(
          children: [
            const Icon(Icons.tune_rounded, size: 18, color: _kPrimary),
            const SizedBox(width: 8),
            _configPill('$_periodsPerDay', 'Periods'),
            const SizedBox(width: 8),
            _configPill('${_periodDuration}m', 'Duration'),
            const SizedBox(width: 8),
            _configPill(_startTime, 'Start'),
            const Spacer(),
            const Icon(Icons.chevron_right_rounded, size: 18, color: Color(0xFF9C8A90)),
          ],
        ),
      ),
    );
  }

  Widget _configPill(String value, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: _kBgA, borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: _kPrimary)),
          const SizedBox(width: 4),
          Text(label, style: const TextStyle(fontSize: 10, color: _kMuted, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _palette() {
    if (_subjects.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
        alignment: Alignment.center,
        child: Text(
            _semester == null ? 'Select a class to see subjects' : 'No subjects assigned to this semester',
            style: const TextStyle(color: Color(0xFF9C8A90))),
      );
    }
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: _kPrimary.withOpacity(0.06), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: _subjects.map((s) => _draggableSubject(s)).toList(),
      ),
    );
  }

  Widget _draggableSubject(TimetableSubjectModel s) {
    final color = _subjectColor(s.subjectId);
    final selected = _selectedSubject == s.subjectId;
    return Draggable<String>(
      data: s.subjectId,
      maxSimultaneousDrags: 1,
      feedback: Material(
        color: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _kPrimary, width: 1.5),
            boxShadow: [BoxShadow(color: const Color(0xFF000000).withOpacity(0.2), blurRadius: 8, offset: const Offset(0, 4))],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.drag_indicator_rounded, size: 16, color: _kPrimary),
              Text(s.code, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: _kInk)),
            ],
          ),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.3, child: _subjectChip(s, color, selected)),
      child: _subjectChip(s, color, selected),
    );
  }

  Widget _subjectChip(TimetableSubjectModel s, Color color, bool selected) {
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedSubject = selected ? null : s.subjectId;
        });
        if (!selected) {
          _toast('${s.name} selected — tap a cell to place', _kPrimary);
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? _kPrimary : color.withOpacity(0.5), width: selected ? 1.8 : 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(selected ? Icons.check_circle_rounded : Icons.drag_indicator_rounded, size: 14, color: selected ? _kPrimary : const Color(0xFF6B7280)),
            const SizedBox(width: 4),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(s.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5, color: _kInk)),
                Text(s.staffName != null ? '${s.code} • ${s.staffName}' : s.code,
                    style: const TextStyle(fontSize: 9, color: _kMuted, fontWeight: FontWeight.w600)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Color _subjectColor(String id) {
    const colors = [
      Color(0xFFEDE9FE), Color(0xFFDBEAFE), Color(0xFFDCFCE7),
      Color(0xFFFEF3C7), Color(0xFFFFEDD5), Color(0xFFFCE7F3),
    ];
    final idx = _subjects.indexWhere((s) => s.subjectId == id);
    return colors[(idx < 0 ? 0 : idx) % colors.length];
  }

  Widget _grid() {
    final days = _activeDays;
    final periods = _periods;
    if (days.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
        alignment: Alignment.center,
        child: const Text('Enable at least one day', style: TextStyle(color: Color(0xFF9C8A90))),
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: _kPrimary.withOpacity(0.06), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Column(
          children: [
            _gridHeader(days),
            ...periods.map((p) => p.isBreak ? _breakRow(p, days) : _periodRow(p, days)).toList(),
          ],
        ),
      ),
    );
  }

  Widget _gridHeader(List<_DayDef> days) {
    return Container(
      color: _kPrimary,
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          const SizedBox(width: 64, child: Text('Period', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800))),
          ...days.map((d) => SizedBox(width: 120, child: Text(d.short, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)))).toList(),
        ],
      ),
    );
  }

  Widget _periodRow(_Period p, List<_DayDef> days) {
    return Container(
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFF0F0F2)))),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: const BoxDecoration(color: Color(0xFFFAFAFA)),
              child: Column(
                children: [
                  Text(p.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11, color: Color(0xFF374151))),
                  const SizedBox(height: 2),
                  Text(p.start, style: const TextStyle(fontSize: 8, color: Color(0xFF9C8A90))),
                  Text(p.end, style: const TextStyle(fontSize: 8, color: Color(0xFF9C8A90))),
                ],
              ),
            ),
          ),
          ...days.map((d) => _dropCell(d.short, p)).toList(),
        ],
      ),
    );
  }

  Widget _breakRow(_Period p, List<_DayDef> days) {
    return Container(
      color: const Color(0xFFFEF9E7),
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(width: 64, child: Text(p.name, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 10, color: Color(0xFFD97706)))),
          ...days.map((_) => SizedBox(
                width: 120,
                child: Center(child: Text(p.name == 'Break' ? '☕ 15m' : '🍽 40m', style: const TextStyle(fontSize: 9, color: Color(0xFFD97706), fontWeight: FontWeight.w600), textAlign: TextAlign.center)),
              )).toList(),
        ],
      ),
    );
  }

  Widget _dropCell(String day, _Period period) {
    final key = _slotKey(day, _periodNum(period.name));
    final cell = _placed[key];
    final color = cell != null ? _subjectColor(cell.subjectId) : null;

    return DragTarget<String>(
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (details) => _placeSubject(day, period.name, details.data),
      builder: (context, candidateData, rejectedData) {
        final isHovering = candidateData.isNotEmpty;
        final hasSelection = _selectedSubject != null;
        return SizedBox(
          width: 120,
          child: GestureDetector(
            onTap: () {
              if (cell == null) {
                if (_selectedSubject != null) {
                  _placeSubject(day, period.name, _selectedSubject!);
                  setState(() => _selectedSubject = null);
                } else {
                  _toast('Select a subject from the palette first', const Color(0xFF9C8A90));
                }
              }
            },
            child: Container(
              margin: const EdgeInsets.all(3),
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: isHovering
                    ? _kPrimary.withOpacity(0.12)
                    : (hasSelection && cell == null ? _kPrimary.withOpacity(0.05) : (color ?? const Color(0xFFF9FAFB))),
                borderRadius: BorderRadius.circular(8),
                border: isHovering
                    ? Border.all(color: _kPrimary, width: 1.6)
                    : (hasSelection && cell == null
                        ? Border.all(color: _kPrimary.withOpacity(0.5), width: 1.2, style: BorderStyle.solid)
                        : (color != null ? Border.all(color: color.withOpacity(0.5)) : Border.all(color: const Color(0xFFE5E7EB)))),
              ),
              child: cell == null
                  ? SizedBox(
                      height: 64,
                      child: Center(
                        child: Text(isHovering ? 'Drop here' : (hasSelection ? 'tap to place' : '+'),
                            style: TextStyle(fontSize: isHovering || hasSelection ? 9 : 18, color: isHovering || hasSelection ? _kPrimary : const Color(0xFFD1D5DB), fontWeight: isHovering || hasSelection ? FontWeight.w800 : FontWeight.w400)),
                      ),
                    )
                  : Stack(
                      children: [
                        GestureDetector(
                          onTap: () => _editRoom(day, period.name),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(cell.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 10.5, color: _kInk), maxLines: 2, overflow: TextOverflow.ellipsis),
                              const SizedBox(height: 2),
                              Text(cell.code, style: const TextStyle(fontSize: 8.5, color: _kMuted, fontWeight: FontWeight.w700)),
                              if (cell.staffName != null)
                                Text(cell.staffName!, style: const TextStyle(fontSize: 8.5, color: _kMuted), maxLines: 1, overflow: TextOverflow.ellipsis),
                              Text(cell.room.isNotEmpty ? 'R${cell.room}' : 'tap for room',
                                  style: TextStyle(fontSize: 8.5, color: cell.room.isNotEmpty ? const Color(0xFF9C8A90) : const Color(0xFFB0BEC5), fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                        Positioned(
                          right: -2, top: -2,
                          child: GestureDetector(
                            onTap: () => _removeSlot(day, period.name),
                            child: Container(
                              width: 18, height: 18,
                              decoration: const BoxDecoration(color: Color(0xFFEF4444), shape: BoxShape.circle),
                              child: const Icon(Icons.close_rounded, size: 12, color: Colors.white),
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _bottomBar() {
    return Container(
      padding: EdgeInsets.fromLTRB(16, 10, 16, 10 + MediaQuery.of(context).padding.bottom),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: [BoxShadow(color: Color(0x140F172A), blurRadius: 14, offset: Offset(0, -4))],
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _placed.clear()),
              child: Container(
                height: 48,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: _kPrimary, width: 1.4)),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.refresh_rounded, size: 16, color: _kPrimary),
                    SizedBox(width: 6),
                    Text('Clear All', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _kPrimary)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: GestureDetector(
              onTap: _saving ? null : _saveTimetable,
              child: Container(
                height: 48,
                decoration: BoxDecoration(color: _kPrimary, borderRadius: BorderRadius.circular(12)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (_saving)
                      const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    else
                      const Icon(Icons.save_rounded, size: 16, color: Colors.white),
                    const SizedBox(width: 6),
                    Text('Save Timetable (${_placed.length})', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showConfigSheet() {
    if (_offering == null || _semester == null) {
      _toast('Select a class first', const Color(0xFFEF4444));
      return;
    }
    int periods = _periodsPerDay;
    int duration = _periodDuration;
    String start = _startTime;
    bool breaks = _showBreaks;
    final startCtrl = TextEditingController(text: _startTime);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx2, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(left: 16, right: 16, top: 16, bottom: MediaQuery.of(ctx).viewInsets.bottom + 16),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Timetable Config', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: _kPrimary)),
                    const SizedBox(height: 4),
                    const Text('Periods, duration, start time', style: TextStyle(fontSize: 12, color: _kMuted)),
                    const SizedBox(height: 16),
                    _sheetLabel('Periods / Day'),
                    _stepper(periods, 1, 12, (v) => setSheetState(() => periods = v)),
                    const SizedBox(height: 14),
                    _sheetLabel('Period Duration (minutes)'),
                    _stepper(duration, 10, 180, (v) => setSheetState(() => duration = v), step: 5),
                    const SizedBox(height: 14),
                    _sheetLabel('College Start Time'),
                    _timeField(startCtrl, (v) => setSheetState(() => start = v)),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        const Expanded(child: Text('Show Breaks', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF374151)))),
                        Switch(value: breaks, activeColor: _kPrimary, onChanged: (v) => setSheetState(() => breaks = v)),
                      ],
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: () {
                          setState(() {
                            _periodsPerDay = periods;
                            _periodDuration = duration;
                            _startTime = start;
                            _showBreaks = breaks;
                          });
                          Navigator.pop(ctx);
                          _saveConfig();
                        },
                        style: ElevatedButton.styleFrom(backgroundColor: _kPrimary, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
                        child: const Text('Apply', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _sheetLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF374151))),
      );

  Widget _stepper(int value, int min, int max, ValueChanged<int> onChanged, {int step = 1}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: _kBgA, borderRadius: BorderRadius.circular(10)),
      child: Row(
        children: [
          Text('$value', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: _kPrimary)),
          const Spacer(),
          GestureDetector(
            onTap: () { if (value > min) onChanged(value - step); },
            child: Container(width: 32, height: 32, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle), child: const Icon(Icons.remove_rounded, size: 16, color: _kPrimary)),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () { if (value < max) onChanged(value + step); },
            child: Container(width: 32, height: 32, decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle), child: const Icon(Icons.add_rounded, size: 16, color: _kPrimary)),
          ),
        ],
      ),
    );
  }

  Widget _timeField(TextEditingController ctrl, ValueChanged<String> onSave) {
    return GestureDetector(
      onTap: () {
        showDialog(
          context: context,
          builder: (dctx) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Text('Select Time', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: _kPrimary)),
            content: TextField(controller: ctrl, decoration: const InputDecoration(hintText: 'HH:MM (24h)', border: OutlineInputBorder())),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dctx), child: const Text('Cancel', style: TextStyle(color: Color(0xFF9C8A90)))),
              ElevatedButton(
                onPressed: () { onSave(ctrl.text.trim()); Navigator.pop(dctx); },
                style: ElevatedButton.styleFrom(backgroundColor: _kPrimary, elevation: 0),
                child: const Text('Set', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        );
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(color: _kBgA, borderRadius: BorderRadius.circular(10), border: Border.all(color: _kBorder)),
        child: Row(
          children: [
            const Icon(Icons.access_time_rounded, size: 16, color: _kPrimary),
            const SizedBox(width: 8),
            Text(ctrl.text, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _kInk)),
            const Spacer(),
            const Icon(Icons.edit_rounded, size: 14, color: Color(0xFF9C8A90)),
          ],
        ),
      ),
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: _kPrimary.withOpacity(0.06), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: child,
    );
  }

  Widget _emptyState(String title, String subtitle) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.info_outline_rounded, size: 40, color: Color(0xFF9C8A90)),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: _kInk)),
            const SizedBox(height: 6),
            Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, color: _kMuted)),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: _kInk, letterSpacing: -0.2)),
      );
}

class _Subtitle extends StatelessWidget {
  final String text;
  const _Subtitle(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Text(text, style: const TextStyle(fontSize: 11, color: _kMuted, height: 1.4)),
      );
}

class _StepHeader extends StatelessWidget {
  final String number;
  final String label;
  const _StepHeader({required this.number, required this.label});
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 22, height: 22,
          decoration: const BoxDecoration(color: _kPrimary, shape: BoxShape.circle),
          alignment: Alignment.center,
          child: Text(number, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900)),
        ),
        const SizedBox(width: 8),
        Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: _kInk)),
      ],
    );
  }
}