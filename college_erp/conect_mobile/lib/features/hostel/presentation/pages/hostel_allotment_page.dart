import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../college_academic/data/models/academic_models.dart';
import '../../../college_academic/data/repositories/college_academic_repository.dart';
import '../../../student/data/models/student_model.dart';
import '../../../student/data/repositories/student_repository.dart';
import '../../data/hostel_models.dart';
import '../providers/hostel_provider.dart';
import '../widgets/hostel_premium_widgets.dart';

/// Hostel Allotment. Adds Department → Class → Student filtering, date picker,
/// confirmation dialog, history search + status filters. Providers,
/// repositories and models unchanged — this file only restyles the UI.
class HostelAllotmentPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const HostelAllotmentPage({super.key, this.collegeId});

  @override
  ConsumerState<HostelAllotmentPage> createState() => _HostelAllotmentPageState();
}

class _HostelAllotmentPageState extends ConsumerState<HostelAllotmentPage> {
  // ── Controllers ──
  final _allotmentDateCtrl = TextEditingController();
  final _historySearchCtrl = TextEditingController();

  // ── Selection state ──
  String? _selectedDepartmentId;
  String? _selectedCourseId;
  StudentModel? _selectedStudent;
  String _selectedHostelId = '';
  String _selectedRoomId = '';
  String _selectedBedId = '';
  String _selectedAllotmentDate = '';

  // ── History filter ──
  String _historyFilter = 'all'; // 'all' | 'active' | 'vacated'
  String _historySearch = '';

  // ── Data lists ──
  List<Department> _departments = [];
  List<Course> _courses = [];
  List<StudentModel> _students = [];
  List<Hostel> _hostels = [];
  List<HostelRoom> _rooms = [];
  List<HostelBed> _beds = [];

  // ── Loading / error state ──
  bool _departmentsLoading = false;
  bool _coursesLoading = false;
  bool _studentsLoading = false;
  bool _hostelsLoading = false;
  bool _roomsLoading = false;
  bool _bedsLoading = false;
  bool _allotting = false;
  String? _departmentsError;
  String? _coursesError;
  String? _studentsError;

  @override
  void dispose() {
    _allotmentDateCtrl.dispose();
    _historySearchCtrl.dispose();
    super.dispose();
  }

  String? get _collegeId => widget.collegeId;

  bool get _hasCollege => _collegeId != null && _collegeId!.isNotEmpty;

  // ── Init ──
  @override
  void initState() {
    super.initState();
    // Default allotment date to today.
    final today = DateTime.now();
    _selectedAllotmentDate =
        '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    _allotmentDateCtrl.text = _selectedAllotmentDate;
    _loadDepartments();
    _loadHostels();
  }

  // ── Academic data ──
  Future<void> _loadDepartments() async {
    if (!_hasCollege) return;
    setState(() {
      _departmentsLoading = true;
      _departmentsError = null;
    });
    try {
      final repo = CollegeAcademicRepository.instance;
      final list = await repo.getDepartments(_collegeId!);
      if (mounted) setState(() => _departments = list);
    } catch (e) {
      if (mounted) setState(() => _departmentsError = e.toString());
    } finally {
      if (mounted) setState(() => _departmentsLoading = false);
    }
  }

  Future<void> _loadCourses(String departmentId) async {
    if (!_hasCollege) return;
    setState(() {
      _coursesLoading = true;
      _coursesError = null;
      _courses = [];
    });
    try {
      final repo = CollegeAcademicRepository.instance;
      final list = await repo.getCourses(_collegeId!, departmentId: departmentId);
      if (mounted) setState(() => _courses = list);
    } catch (e) {
      if (mounted) setState(() => _coursesError = e.toString());
    } finally {
      if (mounted) setState(() => _coursesLoading = false);
    }
  }

  Future<void> _loadStudents() async {
    if (!_hasCollege) return;
    setState(() {
      _studentsLoading = true;
      _studentsError = null;
      _students = [];
    });
    try {
      final repo = StudentRepository();
      final result = await repo.listStudents(
        overrideCollegeId: _collegeId,
        page: 1,
        take: 1000,
      );
      if (mounted) setState(() => _students = result.students);
    } catch (e) {
      if (mounted) setState(() => _studentsError = e.toString());
    } finally {
      if (mounted) setState(() => _studentsLoading = false);
    }
  }

  // ── Hostel / Room / Bed ──
  Future<void> _loadHostels() async {
    if (!_hasCollege) return;
    setState(() => _hostelsLoading = true);
    try {
      await ref.read(hostelsProvider.notifier).load(
        overrideCollegeId: _collegeId,
      );
      final repo = ref.read(hostelRepositoryProvider);
      final list = await repo.listHostels(overrideCollegeId: _collegeId);
      if (mounted) setState(() => _hostels = list);
    } catch (e) {
      if (mounted) setState(() => _snack('Failed to load hostels: $e'));
    } finally {
      if (mounted) setState(() => _hostelsLoading = false);
    }
  }

  Future<void> _loadRooms(String hostelId) async {
    setState(() {
      _roomsLoading = true;
      _rooms = [];
      _beds = [];
      _selectedRoomId = '';
      _selectedBedId = '';
    });
    try {
      final repo = ref.read(hostelRepositoryProvider);
      final list = await repo.listRooms(hostelId, overrideCollegeId: _collegeId);
      if (mounted) setState(() => _rooms = list);
    } catch (e) {
      if (mounted) setState(() => _snack('Failed to load rooms: $e'));
    } finally {
      if (mounted) setState(() => _roomsLoading = false);
    }
  }

  Future<void> _loadBeds(String roomId) async {
    setState(() {
      _bedsLoading = true;
      _beds = [];
      _selectedBedId = '';
    });
    try {
      final repo = ref.read(hostelRepositoryProvider);
      final list = await repo.listBeds(roomId, overrideCollegeId: _collegeId);
      if (mounted)
        setState(() => _beds = list.where((b) => !b.isOccupied).toList());
    } catch (e) {
      if (mounted) setState(() => _snack('Failed to load beds: $e'));
    } finally {
      if (mounted) setState(() => _bedsLoading = false);
    }
  }

  // ── Selection handlers ──
  void _onDepartmentChanged(String? value) {
    if (value == null) return;
    setState(() {
      _selectedDepartmentId = value;
      _selectedCourseId = null;
      _selectedStudent = null;
      _courses = [];
    });
    _loadCourses(value);
    _loadStudents();
  }

  void _onCourseChanged(String? value) {
    if (value == null) return;
    setState(() {
      _selectedCourseId = value;
      _selectedStudent = null;
    });
  }

  void _clearStudent() {
    setState(() {
      _selectedStudent = null;
      _students = [];
    });
  }

  List<StudentModel> get _filteredStudents {
    return _students.where((s) {
      final deptMatch = _selectedDepartmentId == null ||
          _selectedDepartmentId!.isEmpty ||
          s.departmentId == _selectedDepartmentId;
      final courseMatch = _selectedCourseId == null ||
          _selectedCourseId!.isEmpty ||
          s.courseId == _selectedCourseId;
      return deptMatch && courseMatch;
    }).toList();
  }

  void _onHostelChanged(String? value) {
    if (value == null) return;
    setState(() {
      _selectedHostelId = value;
      _selectedRoomId = '';
      _selectedBedId = '';
      _rooms = [];
      _beds = [];
    });
    _loadRooms(value);
  }

  void _onRoomChanged(String? value) {
    if (value == null) return;
    setState(() {
      _selectedRoomId = value;
      _selectedBedId = '';
      _beds = [];
    });
    _loadBeds(value);
  }

  void _onBedChanged(String? value) => setState(() => _selectedBedId = value ?? '');

  // ── Date picker (today default, no future dates) ──
  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_selectedAllotmentDate) ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: now, // no future dates
    );
    if (picked != null && mounted) {
      final d = picked;
      final iso = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      setState(() {
        _selectedAllotmentDate = iso;
        _allotmentDateCtrl.text = iso;
      });
    }
  }

  // ── Allotment confirmation dialog ──
  Future<bool?> _showAllotmentConfirmDialog() {
    return showDialog<bool>(
      context: context,
      builder: (_) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: SingleChildScrollView(
          child: Container(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: AppColors.primary.withOpacity(0.12),
                  child: const Icon(Icons.bed_rounded, color: AppColors.primary),
                ),
                const SizedBox(height: 16),
                const Text('Confirm Allotment',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                const SizedBox(height: 12),
                const Text(
                  'Review the allotment details before saving.',
                  style: TextStyle(fontSize: 13, color: AppColors.textMuted),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                _confirmRow(Icons.person_rounded, 'Student', '${_selectedStudent?.name} (${_selectedStudent?.admissionNo})'),
                _confirmRow(Icons.apartment_rounded, 'Hostel', _hostels.firstWhere((h) => h.id == _selectedHostelId, orElse: () => _hostels.first).name),
                _confirmRow(Icons.meeting_room_rounded, 'Room', 'Room ${_rooms.firstWhere((r) => r.id == _selectedRoomId, orElse: () => _rooms.first).roomNumber}'),
                _confirmRow(Icons.bed_rounded, 'Bed', 'Bed ${_beds.firstWhere((b) => b.id == _selectedBedId, orElse: () => _beds.first).bedNumber}'),
                _confirmRow(Icons.calendar_today_rounded, 'Date', _selectedAllotmentDate),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: HPrimaryButton(
                        text: 'Cancel',
                        onPressed: () => Navigator.pop(context, false),
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: HPrimaryButton(
                        text: 'Confirm',
                        onPressed: () => Navigator.pop(context, true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _confirmRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label,
                    style: const TextStyle(fontSize: 11, color: AppColors.textMuted, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(value,
                    style: const TextStyle(fontSize: 13, color: AppColors.textPrimary, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Allotment ──
  Future<void> _allot() async {
    if (_selectedStudent == null ||
        _selectedHostelId.isEmpty ||
        _selectedRoomId.isEmpty ||
        _selectedBedId.isEmpty ||
        _selectedAllotmentDate.isEmpty) {
      _snack('All fields required');
      return;
    }

    // Confirm before saving.
    final confirmed = await _showAllotmentConfirmDialog();
    if (confirmed != true) return;

    setState(() => _allotting = true);
    try {
      await ref.read(hostelAllotmentsProvider.notifier).allot(
        studentId: _selectedStudent!.id,
        hostelId: _selectedHostelId,
        roomId: _selectedRoomId,
        bedId: _selectedBedId,
        allotmentDate: _selectedAllotmentDate,
        overrideCollegeId: _collegeId,
      );
      if (mounted) {
        setState(() {
          _selectedStudent = null;
          _selectedHostelId = '';
          _selectedRoomId = '';
          _selectedBedId = '';
          _selectedAllotmentDate = _allotmentDateCtrl.text; // keep today's date
          _rooms = [];
          _beds = [];
          _allotmentDateCtrl.clear();
          _allotmentDateCtrl.text = _selectedAllotmentDate;
          _students = [];
          _courses = [];
          _selectedDepartmentId = null;
          _selectedCourseId = null;
        });
        _snack('Bed allotted');
      }
    } catch (e) {
      if (mounted) _snack('Allotment failed: $e');
    } finally {
      if (mounted) setState(() => _allotting = false);
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  // ── History filter helpers ──
  List<HostelAllotment> _filteredAllotments(List<HostelAllotment> all) {
    final q = _historySearch.trim().toLowerCase();
    return all.where((a) {
      final matchesSearch = q.isEmpty ||
          a.studentName.toLowerCase().contains(q) ||
          a.studentAdmissionNo.toLowerCase().contains(q);
      final matchesStatus = _historyFilter == 'all' ||
          (_historyFilter == 'active' && a.isActive) ||
          (_historyFilter == 'vacated' && !a.isActive);
      return matchesSearch && matchesStatus;
    }).toList();
  }

  void _onHistorySearchChanged(String v) => setState(() => _historySearch = v);

  Future<void> _vacate(String allotmentId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: SingleChildScrollView(
          child: Container(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: AppColors.danger.withOpacity(0.12),
                  child: const Icon(Icons.exit_to_app_rounded, color: AppColors.danger),
                ),
                const SizedBox(height: 16),
                const Text('Vacate Bed',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                const SizedBox(height: 12),
                const Text('Are you sure you want to vacate this bed?',
                    style: TextStyle(fontSize: 13, color: AppColors.textMuted),
                    textAlign: TextAlign.center),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: HPrimaryButton(
                        text: 'Cancel',
                        onPressed: () => Navigator.pop(context, false),
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: HPrimaryButton(
                        text: 'Vacate',
                        onPressed: () => Navigator.pop(context, true),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(hostelAllotmentsProvider.notifier).vacate(
        allotmentId,
        overrideCollegeId: _collegeId,
      );
      if (mounted) _snack('Bed vacated');
    } catch (e) {
      if (mounted) _snack('Vacate failed: $e');
    }
  }

  String _formatDate(String dateStr) {
    try {
      final d = DateTime.parse(dateStr);
      return '${d.day}/${d.month}/${d.year}';
    } catch (_) {
      return dateStr;
    }
  }

  // ═════════════════════════ UI ═════════════════════════

  Text _t(String v, double size,
          [Color c = AppColors.textPrimary, FontWeight w = FontWeight.w600]) =>
      Text(v,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: size, color: c, fontWeight: w, height: 1.25));

  Color _tint(Color c, [double o = 0.1]) =>
      Color.alphaBlend(c.withOpacity(o), AppColors.surface);

  @override
  Widget build(BuildContext context) {
    final allotmentsAsync = ref.watch(hostelAllotmentsProvider);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: Column(children: [
            _header(),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                        12, 10, 12, 24 + MediaQuery.of(context).padding.bottom),
                    children: [
                      _studentCard(),
                      const SizedBox(height: 12),
                      _detailsCard(),
                      const SizedBox(height: 16),
                      _tab('Allotment History', Icons.history_rounded),
                      const SizedBox(height: 10),
                      _historyFilterBar(),
                      const SizedBox(height: 10),
                      ...allotmentsAsync.when<List<Widget>>(
                        data: (all) {
                          final list = _filteredAllotments(all);
                          if (list.isEmpty) {
                            return [
                              Padding(
                                padding: const EdgeInsets.only(top: 24),
                                child: Column(children: [
                                  CircleAvatar(
                                    radius: 30,
                                    backgroundColor: _tint(AppColors.primary),
                                    child: const Icon(Icons.bed_rounded,
                                        size: 32, color: AppColors.primary),
                                  ),
                                  const SizedBox(height: 10),
                                  _t(
                                      _historyFilter == 'all'
                                          ? 'No allotments yet'
                                          : 'No matching allotments',
                                      14,
                                      AppColors.primary,
                                      FontWeight.w800),
                                  _t('Allot beds to students to get started', 12,
                                      AppColors.textMuted),
                                ]),
                              ),
                            ];
                          }
                          return list.map(_allotmentCard).toList();
                        },
                        loading: () => const [
                          Padding(
                            padding: EdgeInsets.all(32),
                            child: Center(
                                child: CircularProgressIndicator(
                                    color: AppColors.primary)),
                          ),
                        ],
                        error: (e, _) => [
                          HErrorState(
                            message: e.toString().replaceAll('Exception: ', ''),
                            onRetry: () => ref
                                .read(hostelAllotmentsProvider.notifier)
                                .load(overrideCollegeId: _collegeId),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _header() => ClipPath(
        clipper: _WaveClipper(),
        child: Container(
          decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
          padding: EdgeInsets.fromLTRB(
              4, MediaQuery.of(context).padding.top + 8, 12, 22),
          child: Row(children: [
            IconButton(
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            const Icon(Icons.people_rounded, size: 32, color: Colors.white),
            const SizedBox(width: 10),
            Container(width: 1, height: 34, color: Colors.white38),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _t('Student Allotment', 18, Colors.white, FontWeight.w800),
                  _t('Allot and vacate beds', 12, Colors.white),
                ],
              ),
            ),
          ]),
        ),
      );

  BoxDecoration _cardDeco() => BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: AppColors.primary.withOpacity(.10),
              blurRadius: 12,
              offset: const Offset(0, 4)),
        ],
      );

  Widget _tab(String title, IconData icon) => Align(
        alignment: Alignment.centerLeft,
        child: ClipPath(
          clipper: _TabClipper(),
          child: Container(
            width: 230,
            height: 38,
            padding: const EdgeInsets.only(left: 14),
            decoration:
                const BoxDecoration(gradient: AppColors.primaryGradient),
            child: Row(children: [
              Icon(icon, size: 19, color: Colors.white),
              const SizedBox(width: 8),
              _t(title, 14, Colors.white, FontWeight.w800),
            ]),
          ),
        ),
      );

  Widget _section(String title, IconData icon, List<Widget> children) =>
      Container(
        decoration: _cardDeco(),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration:
                const BoxDecoration(gradient: AppColors.primaryGradient),
            child: Row(children: [
              Icon(icon, size: 20, color: Colors.white),
              const SizedBox(width: 10),
              _t(title, 14, Colors.white, FontWeight.w800),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: children),
          ),
        ]),
      );

  OutlineInputBorder _border(Color c) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: c),
      );

  InputDecoration _dec(String hint, [IconData? icon]) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 13, color: AppColors.textMuted),
        prefixIcon: icon == null
            ? null
            : Icon(icon, size: 18, color: AppColors.textMuted),
        isDense: true,
        filled: true,
        fillColor: AppColors.surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: _border(AppColors.border),
        enabledBorder: _border(AppColors.border),
        focusedBorder: _border(AppColors.primary),
      );

  /// Label + loading / error / empty status + the field itself.
  Widget _field(String label,
      {required Widget input,
      bool loading = false,
      bool empty = false,
      String? error,
      String emptyText = '',
      VoidCallback? onRetry}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: _t(label, 12, AppColors.textMuted, FontWeight.w700)),
          if (loading)
            const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: AppColors.primary)),
        ]),
        const SizedBox(height: 4),
        if (error != null && onRetry != null) ...[
          _errorRow(error, onRetry),
          const SizedBox(height: 6),
        ],
        if (empty && !loading && error == null) ...[
          Row(children: [
            Expanded(child: _t(emptyText, 12, AppColors.textMuted)),
            if (onRetry != null)
              TextButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Refresh', style: TextStyle(fontSize: 12)),
              ),
          ]),
        ],
        input,
      ]),
    );
  }

  Widget _studentCard() {
    final filtered = _filteredStudents;
    final showStudents =
        _selectedDepartmentId != null && _selectedDepartmentId!.isNotEmpty;

    return _section('Student Selection', Icons.school_rounded, [
      _field(
        'Department',
        loading: _departmentsLoading,
        error: _departmentsError,
        empty: _departments.isEmpty && _hasCollege,
        emptyText: 'No departments found',
        onRetry: _loadDepartments,
        input: DropdownButtonFormField<String>(
          isExpanded: true,
          value: _selectedDepartmentId != null &&
                  _selectedDepartmentId!.isNotEmpty
              ? _selectedDepartmentId
              : null,
          decoration: _dec('Select department', Icons.account_tree_rounded),
          style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
          items: _departments
              .map((d) => DropdownMenuItem(
                    value: d.id,
                    child: Text('${d.name} (${d.code})',
                        overflow: TextOverflow.ellipsis),
                  ))
              .toList(),
          onChanged: _hasCollege ? _onDepartmentChanged : null,
        ),
      ),
      if (_selectedDepartmentId != null)
        _field(
          'Class / Course',
          loading: _coursesLoading,
          error: _coursesError,
          empty: _courses.isEmpty,
          emptyText: 'No classes found',
          onRetry: () => _loadCourses(_selectedDepartmentId!),
          input: DropdownButtonFormField<String>(
            isExpanded: true,
            value: _selectedCourseId != null && _selectedCourseId!.isNotEmpty
                ? _selectedCourseId
                : null,
            decoration: _dec('Select class', Icons.class_rounded),
            style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
            items: _courses
                .map((c) => DropdownMenuItem(
                      value: c.id,
                      child: Text('${c.name} (${c.code})',
                          overflow: TextOverflow.ellipsis),
                    ))
                .toList(),
            onChanged: _onCourseChanged,
          ),
        ),
      if (showStudents)
        _field(
          'Student',
          loading: _studentsLoading,
          error: _studentsError,
          empty: filtered.isEmpty,
          emptyText: 'No students found for this department and class',
          onRetry: _loadStudents,
          input: filtered.isEmpty
              ? const SizedBox.shrink()
              : DropdownButtonFormField<StudentModel>(
                  isExpanded: true,
                  value: _selectedStudent,
                  decoration: _dec('Select a student', Icons.person_rounded),
                  style: const TextStyle(
                      fontSize: 14, color: AppColors.textPrimary),
                  items: filtered
                      .map((s) => DropdownMenuItem<StudentModel>(
                            value: s,
                            child: Text('${s.name}  |  ${s.admissionNo}',
                                overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: (s) => setState(() => _selectedStudent = s),
                ),
        ),
      if (_selectedStudent != null) _studentPreview(_selectedStudent!),
    ]);
  }

  Widget _studentPreview(StudentModel s) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _tint(AppColors.primary, .06),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.primary.withOpacity(.2)),
        ),
        child: Row(children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: AppColors.primary,
            child: const Icon(Icons.person_rounded, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _t(s.name, 15, AppColors.textPrimary, FontWeight.w800),
                _t('ID: ${s.studentId}  |  Admission: ${s.admissionNo}', 12,
                    AppColors.textMuted),
                _t('Dept: ${s.department ?? 'N/A'}  |  Year/Sem: ${s.semester?.toString() ?? 'N/A'}',
                    12, AppColors.textMuted),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close_rounded,
                color: AppColors.textMuted, size: 20),
            onPressed: _clearStudent,
          ),
        ]),
      );

  Widget _detailsCard() => _section('Allotment Details', Icons.bed_rounded, [
        _field(
          'Hostel',
          loading: _hostelsLoading,
          empty: _hostels.isEmpty,
          emptyText: 'No hostels found',
          input: DropdownButtonFormField<String>(
            isExpanded: true,
            value: _selectedHostelId.isEmpty ? null : _selectedHostelId,
            decoration: _dec('Select hostel', Icons.apartment_rounded),
            style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
            items: _hostels
                .map((h) => DropdownMenuItem(
                      value: h.id,
                      child: Text(
                          '${h.name} (${h.type == 'BOYS' ? 'Boys' : 'Girls'})',
                          overflow: TextOverflow.ellipsis),
                    ))
                .toList(),
            onChanged: _onHostelChanged,
          ),
        ),
        if (_selectedHostelId.isNotEmpty)
          _field(
            'Room',
            loading: _roomsLoading,
            empty: _rooms.isEmpty,
            emptyText: 'No rooms found',
            input: DropdownButtonFormField<String>(
              isExpanded: true,
              value: _selectedRoomId.isEmpty ? null : _selectedRoomId,
              decoration: _dec('Select room', Icons.meeting_room_rounded),
              style:
                  const TextStyle(fontSize: 14, color: AppColors.textPrimary),
              items: _rooms
                  .map((r) => DropdownMenuItem(
                        value: r.id,
                        child: Text(
                            'Room ${r.roomNumber} (${r.availableBeds}/${r.capacity} available)',
                            overflow: TextOverflow.ellipsis),
                      ))
                  .toList(),
              onChanged: _onRoomChanged,
            ),
          ),
        if (_selectedRoomId.isNotEmpty)
          _field(
            'Bed',
            loading: _bedsLoading,
            empty: _beds.isEmpty,
            emptyText: 'No available beds',
            input: DropdownButtonFormField<String>(
              isExpanded: true,
              value: _selectedBedId.isEmpty ? null : _selectedBedId,
              decoration: _dec('Select bed', Icons.bed_rounded),
              style:
                  const TextStyle(fontSize: 14, color: AppColors.textPrimary),
              items: _beds
                  .map((b) => DropdownMenuItem(
                        value: b.id,
                        child: Text('Bed ${b.bedNumber}'),
                      ))
                  .toList(),
              onChanged: _onBedChanged,
            ),
          ),
        _field(
          'Allotment Date (future dates not allowed)',
          input: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: _pickDate,
            child: Container(
              height: 46,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(children: [
                const Icon(Icons.calendar_month_rounded,
                    size: 18, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                    child: _t(_selectedAllotmentDate, 14, AppColors.textPrimary,
                        FontWeight.w800)),
                const Icon(Icons.keyboard_arrow_down_rounded,
                    color: AppColors.textMuted),
              ]),
            ),
          ),
        ),
        Material(
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: _allotting ? null : _allot,
            child: Ink(
              height: 50,
              decoration:
                  const BoxDecoration(gradient: AppColors.primaryGradient),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                _allotting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.bed_rounded,
                        size: 20, color: Colors.white),
                const SizedBox(width: 10),
                _t('Allot Bed', 15, Colors.white, FontWeight.w800),
              ]),
            ),
          ),
        ),
      ]);

  Widget _errorRow(String message, VoidCallback onRetry) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.danger.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.danger.withOpacity(0.3)),
      ),
      child: Row(children: [
        const Icon(Icons.error_outline_rounded,
            size: 18, color: AppColors.danger),
        const SizedBox(width: 8),
        Expanded(
          child: Text(message,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: AppColors.danger)),
        ),
        TextButton(
          onPressed: onRetry,
          child: const Text('Retry',
              style: TextStyle(
                  fontSize: 12,
                  color: AppColors.primary,
                  fontWeight: FontWeight.w800)),
        ),
      ]),
    );
  }

  // ── History filter bar ──
  Widget _historyFilterBar() => Column(children: [
        TextField(
          controller: _historySearchCtrl,
          onChanged: _onHistorySearchChanged,
          style: const TextStyle(fontSize: 14),
          decoration:
              _dec('Search student name or admission number', Icons.search_rounded),
        ),
        const SizedBox(height: 8),
        Row(children: [
          _filterChip('All', 'all'),
          const SizedBox(width: 8),
          _filterChip('Active', 'active'),
          const SizedBox(width: 8),
          _filterChip('Vacated', 'vacated'),
        ]),
      ]);

  Widget _filterChip(String label, String value) {
    final active = _historyFilter == value;
    return Expanded(
      child: Material(
        color: active ? AppColors.primary : _tint(AppColors.primary, .12),
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => setState(() => _historyFilter = value),
          child: Container(
            height: 36,
            alignment: Alignment.center,
            child: _t(label, 13, active ? Colors.white : AppColors.textPrimary,
                FontWeight.w700),
          ),
        ),
      ),
    );
  }

  Widget _pill(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
            color: _tint(color, .14), borderRadius: BorderRadius.circular(20)),
        child: _t(label, 11, color, FontWeight.w800),
      );

  Widget _allotmentCard(HostelAllotment a) {
    final isActive = a.isActive;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: _cardDeco(),
      child: Column(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: AppColors.primary,
            child: const Icon(Icons.bed_rounded, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _t(a.studentName, 15, AppColors.textPrimary, FontWeight.w800),
                _t(a.studentAdmissionNo, 12, AppColors.textMuted),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  _pill(a.hostelType == 'BOYS' ? 'Boys Hostel' : 'Girls Hostel',
                      AppColors.primary),
                  _pill(isActive ? 'Active' : 'Vacated',
                      isActive ? AppColors.success : AppColors.textMuted),
                ]),
              ],
            ),
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          const Icon(Icons.apartment_rounded,
              size: 15, color: AppColors.primary),
          const SizedBox(width: 6),
          Expanded(
            child: _t('${a.hostelName} > Room ${a.roomNumber} > Bed ${a.bedNumber}',
                12, AppColors.textPrimary, FontWeight.w700),
          ),
        ]),
        const SizedBox(height: 4),
        Row(children: [
          const Icon(Icons.event_rounded, size: 15, color: AppColors.primary),
          const SizedBox(width: 6),
          Expanded(
            child: _t('Allotted: ${_formatDate(a.allotmentDate)}', 12,
                AppColors.textMuted),
          ),
          if (isActive)
            Material(
              color: _tint(AppColors.danger, .1),
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => _vacate(a.id),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.exit_to_app_rounded,
                        size: 16, color: AppColors.danger),
                    const SizedBox(width: 6),
                    _t('Vacate', 12, AppColors.danger, FontWeight.w800),
                  ]),
                ),
              ),
            ),
        ]),
      ]),
    );
  }
}

class _WaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..lineTo(0, s.height - 8)
    ..quadraticBezierTo(s.width * .45, s.height + 4, s.width * .75, s.height - 3)
    ..quadraticBezierTo(s.width * .9, s.height - 7, s.width, s.height - 18)
    ..lineTo(s.width, 0)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _TabClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..lineTo(s.width, 0)
    ..quadraticBezierTo(s.width - 14, s.height, s.width - 40, s.height)
    ..lineTo(0, s.height)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}