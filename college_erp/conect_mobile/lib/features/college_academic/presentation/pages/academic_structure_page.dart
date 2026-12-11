import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/academic_models.dart';
import '../providers/college_academic_provider.dart';
import '../widgets/academic_widgets.dart'
    show AcademicLoadingState, AcademicErrorState, AcademicEmptyState;

/// Course Structure Management — REAL DATA.
/// Course → Years (by duration) → Semesters → Subjects, all on one screen.
/// Backed by the live academic API (courses, academic years, course offerings,
/// semesters, subjects, course-subjects). Every mutation persists immediately.
class CourseStructureManagementPage extends ConsumerStatefulWidget {
  final String collegeId;
  const CourseStructureManagementPage({super.key, required this.collegeId});

  @override
  ConsumerState<CourseStructureManagementPage> createState() =>
      _CourseStructureManagementPageState();
}

class _CourseStructureManagementPageState
    extends ConsumerState<CourseStructureManagementPage> {
  bool _isLoading = true;
  String _error = '';

  // ── Selections ──
  Course? _course;
  AcademicYearItem? _year;

  // ── Loaded reference data ──
  List<Course> _courses = [];
  List<AcademicYearItem> _years = [];
  List<CourseOffering> _offerings = [];
  List<Semester> _semesters = [];
  List<CourseSubject> _courseSubjects = [];
  List<Subject> _subjectMaster = [];

  final Set<int> _expandedYears = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  // ══════════════════════════════════════════════════════════════
  //  DATA LOADING
  // ══════════════════════════════════════════════════════════════

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = '';
    });
    try {
      final notifier = ref.read(collegeAcademicProvider.notifier);
      final collegeId = widget.collegeId;

      // Load reference data in parallel-ish sequence (notifier holds one state).
      await notifier.loadCourses(collegeId);
      await notifier.loadAcademicYears(collegeId);
      await notifier.loadOfferings(collegeId);
      await notifier.loadSubjects(collegeId);

      _courses = notifier.courses;
      _years = notifier.years;
      _offerings = notifier.offerings;
      _subjectMaster = notifier.subjects;

      // Pick default course + current academic year.
      _course ??= _courses.isNotEmpty ? _courses.first : null;
      if (_year == null && _years.isNotEmpty) {
        _year = _years.firstWhere(
          (y) => y.isCurrent,
          orElse: () => _years.first,
        );
      }

      await _loadSemestersAndSubjects();

      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _error = e.toString();
        });
      }
    }
  }

  /// Loads semesters + course-subjects for the selected course/year.
  Future<void> _loadSemestersAndSubjects() async {
    final notifier = ref.read(collegeAcademicProvider.notifier);
    final collegeId = widget.collegeId;
    final course = _course;
    final year = _year;
    if (course == null || year == null) {
      _semesters = [];
      _courseSubjects = [];
      return;
    }

    // Find the offering for this course + year + each year-of-study.
    final relevantOfferings = _offerings
        .where((o) =>
            o.courseId == course.id && o.academicYearId == year.id)
        .toList();

    // Load semesters for all offerings of this course/year.
    final allSemesters = <Semester>[];
    for (final o in relevantOfferings) {
      await notifier.loadSemesters(collegeId, courseOfferingId: o.id);
      allSemesters.addAll(notifier.semesters
          .where((s) => s.courseOfferingId == o.id));
    }
    _semesters = allSemesters;

    // Load all course-subjects for this course/year's offerings.
    final allCs = <CourseSubject>[];
    for (final o in relevantOfferings) {
      await notifier.loadCourseSubjects(
        collegeId: collegeId,
        courseOfferingId: o.id,
      );
      allCs.addAll(
          notifier.courseSubjects.where((cs) => cs.courseOfferingId == o.id));
    }
    _courseSubjects = allCs;
  }

  // ══════════════════════════════════════════════════════════════
  //  DERIVED MODEL
  // ══════════════════════════════════════════════════════════════

  /// Groups offerings by year-of-study, then semesters under each offering.
  List<_YearView> get _yearViews {
    final course = _course;
    if (course == null) return [];
    final duration = course.durationYears;
    final result = <_YearView>[];
    for (var y = 1; y <= duration; y++) {
      final offering = _offerings.where((o) =>
          o.courseId == course.id &&
          o.academicYearId == _year?.id &&
          o.yearOfStudy == y).toList();
      final sems = <Semester>[];
      final csBySem = <String, List<CourseSubject>>{};
      for (final o in offering) {
        final oSem = _semesters
            .where((s) => s.courseOfferingId == o.id)
            .toList()
          ..sort((a, b) => a.semesterNumber.compareTo(b.semesterNumber));
        sems.addAll(oSem);
        for (final s in oSem) {
          csBySem[s.id] = _courseSubjects
              .where((cs) => cs.semesterId == s.id)
              .toList();
        }
      }
      result.add(_YearView(
        number: y,
        offering: offering.isNotEmpty ? offering.first : null,
        semesters: sems,
        subjectsBySemester: csBySem,
      ));
    }
    return result;
  }

  int get _totalSemesters =>
      _yearViews.fold<int>(0, (a, y) => a + y.semesters.length);
  int get _totalSubjects =>
      _courseSubjects.length;

  // ══════════════════════════════════════════════════════════════
  //  MUTATIONS (persist to backend)
  // ══════════════════════════════════════════════════════════════

  Future<void> _addSemester(_YearView year) async {
    final course = _course;
    final academicYear = _year;
    if (course == null || academicYear == null) return;

    final notifier = ref.read(collegeAcademicProvider.notifier);

    // Resolve (or auto-create) the course offering for this year-of-study.
    CourseOffering? offering = year.offering;
    if (offering == null) {
      offering = await notifier.createOffering(
        collegeId: widget.collegeId,
        courseId: course.id,
        academicYearId: academicYear.id,
        yearOfStudy: year.number,
      );
      if (offering == null) {
        if (mounted) {
          showAcademicSnackBar(context,
              message: notifier.lastError ??
                  'Failed to create course offering',
              isError: true);
        }
        return;
      }
      // Refresh offerings so _yearViews reflects the new offering.
      await notifier.loadOfferings(widget.collegeId);
      _offerings = notifier.offerings;
      if (mounted) {
        setState(() {});
        showAcademicSnackBar(context,
            message: 'Course offering created for Year ${year.number}');
      }
    }

    final used = year.semesters.map((s) => s.semesterNumber).toSet();
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddSemesterSheet(usedNumbers: used),
    );
    if (result == null) return;

    final created = await notifier.createSemester(
      collegeId: widget.collegeId,
      courseOfferingId: offering.id,
      academicYearId: academicYear.id,
      semesterNumber: result['number'] as int,
      name: result['name'] as String,
    );
    if (created == null) {
      if (mounted) {
        showAcademicSnackBar(context,
            message: notifier.lastError ?? 'Failed to add semester',
            isError: true);
      }
      return;
    }
    await _loadSemestersAndSubjects();
    if (mounted) {
      setState(() {});
      showAcademicSnackBar(context, message: 'Semester added');
    }
  }

  Future<void> _editSemester(_YearView year, Semester s) async {
    final used = year.semesters
        .where((x) => x.id != s.id)
        .map((x) => x.semesterNumber)
        .toSet();
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddSemesterSheet(
        usedNumbers: used,
        initialName: s.name,
        initialNumber: s.semesterNumber,
      ),
    );
    if (result == null) return;

    final notifier = ref.read(collegeAcademicProvider.notifier);
    final ok = await notifier.updateSemester(
      collegeId: widget.collegeId,
      semesterId: s.id,
      name: result['name'] as String,
    );
    if (!ok) {
      if (mounted) {
        showAcademicSnackBar(context,
            message: notifier.lastError ?? 'Failed to update semester',
            isError: true);
      }
      return;
    }
    await _loadSemestersAndSubjects();
    if (mounted) {
      setState(() {});
      showAcademicSnackBar(context, message: 'Semester updated');
    }
  }

  Future<void> _deleteSemester(Semester s) async {
    final ok = await showAcademicConfirmDialog(
      context,
      title: 'Delete Semester',
      subtitle: 'Remove "${s.name}" and its subjects?',
    );
    if (ok != true) return;

    final notifier = ref.read(collegeAcademicProvider.notifier);
    final success =
        await notifier.deleteSemester(widget.collegeId, s.id);
    if (!success) {
      if (mounted) {
        showAcademicSnackBar(context,
            message: notifier.lastError ?? 'Failed to delete semester',
            isError: true);
      }
      return;
    }
    await _loadSemestersAndSubjects();
    if (mounted) {
      setState(() {});
      showAcademicSnackBar(context, message: 'Semester removed');
    }
  }

  Future<void> _assignSubjects(_YearView year, Semester s) async {
    final offering = year.offering;
    if (offering == null) return;
    final assigned = _courseSubjects
        .where((cs) => cs.semesterId == s.id)
        .map((cs) => cs.subjectId)
        .toSet();
    final available =
        _subjectMaster.where((m) => !assigned.contains(m.id)).toList();
    final selected = await showModalBottomSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SubjectPickerSheet(
          subjects: available, semesterLabel: 'Semester ${s.semesterNumber}'),
    );
    if (selected == null || selected.isEmpty) return;

    final notifier = ref.read(collegeAcademicProvider.notifier);
    var assignedCount = 0;
    for (final id in selected) {
      final cs = await notifier.assignSubject(
        collegeId: widget.collegeId,
        courseOfferingId: offering.id,
        semesterId: s.id,
        subjectId: id,
      );
      if (cs != null) assignedCount++;
    }
    await _loadSemestersAndSubjects();
    if (mounted) {
      setState(() {});
      showAcademicSnackBar(context,
          message: '$assignedCount subject(s) assigned',
          isError: assignedCount == 0);
    }
  }

  Future<void> _removeSubject(CourseSubject cs) async {
    final ok = await showAcademicConfirmDialog(
      context,
      title: 'Remove Subject',
      subtitle: 'Remove "${cs.subjectName}" from this semester?',
    );
    if (ok != true) return;

    final notifier = ref.read(collegeAcademicProvider.notifier);
    final success =
        await notifier.unassignCourseSubject(widget.collegeId, cs.id);
    if (!success) {
      if (mounted) {
        showAcademicSnackBar(context,
            message: notifier.lastError ?? 'Failed to remove subject',
            isError: true);
      }
      return;
    }
    await _loadSemestersAndSubjects();
    if (mounted) {
      setState(() {});
      showAcademicSnackBar(context, message: 'Subject removed');
    }
  }

  void _expandAll() => setState(() {
        _expandedYears
          ..clear()
          ..addAll(_yearViews.map((y) => y.number));
      });
  void _collapseAll() => setState(() => _expandedYears.clear());

  Future<void> _reload() async {
    await _load();
    if (mounted) showAcademicSnackBar(context, message: 'Course structure reloaded');
  }

  // ══════════════════════════════════════════════════════════════
  //  BUILD
  // ══════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        elevation: 0,
        centerTitle: false,
        title: const Text('Course Structure',
            style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.4)),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded),
            onSelected: (v) {
              switch (v) {
                case 'expand':
                  _expandAll();
                  break;
                case 'collapse':
                  _collapseAll();
                  break;
                case 'reload':
                  _reload();
                  break;
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'expand', child: Text('Expand All Years')),
              PopupMenuItem(
                  value: 'collapse', child: Text('Collapse All Years')),
              PopupMenuItem(value: 'reload', child: Text('Reload Data')),
            ],
          ),
        ],
      ),
      body: SafeArea(child: _buildBody()),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const AcademicLoadingState(message: 'Loading course structure…');
    }
    if (_error.isNotEmpty) {
      return AcademicErrorState(message: _error, onRetry: _load);
    }
    if (_courses.isEmpty) {
      return AcademicEmptyState(
        icon: Icons.school_rounded,
        title: 'No courses found',
        subtitle: 'Add a course in Academic → Courses to build its structure.',
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: [
          _selectorCard(),
          const SizedBox(height: 12),
          _courseInfoCard(),
          const SizedBox(height: 12),
          _summaryRow(),
          const SizedBox(height: 16),
          ..._yearViews.map(_yearCard),
          const SizedBox(height: 8),
          _reloadButton(),
        ],
      ),
    );
  }

  Widget _selectorCard() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          _dropdownField<Course>(
            label: 'Course',
            value: _course,
            items: _courses,
            display: (c) => '${c.name} (${c.code})',
            onChanged: (c) async {
              setState(() {
                _course = c;
                _expandedYears.clear();
              });
              await _loadSemestersAndSubjects();
              if (mounted) setState(() {});
            },
          ),
          const SizedBox(height: 10),
          _dropdownField<AcademicYearItem>(
            label: 'Academic Year',
            value: _year,
            items: _years,
            display: (y) => y.name + (y.isCurrent ? ' (Current)' : ''),
            onChanged: (y) async {
              setState(() {
                _year = y;
                _expandedYears.clear();
              });
              await _loadSemestersAndSubjects();
              if (mounted) setState(() {});
            },
          ),
        ],
      ),
    );
  }

  Widget _dropdownField<T>({
    required String label,
    required T? value,
    required List<T> items,
    required String Function(T) display,
    required Future<void> Function(T) onChanged,
  }) {
    // Guard: if the selected value is no longer in items, fall back to null
    // so DropdownButton does not assert.
    final T? safeValue =
        (value != null && items.contains(value)) ? value as T : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: AppColors.textMuted,
                letterSpacing: 0.3)),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              isExpanded: true,
              value: safeValue,
              icon: const Icon(Icons.expand_more_rounded,
                  color: AppColors.textMuted),
              style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary),
              items: items
                  .map((e) => DropdownMenuItem<T>(
                        value: e,
                        child: Text(display(e),
                            overflow: TextOverflow.ellipsis),
                      ))
                  .toList(),
              onChanged: items.isEmpty
                  ? null
                  : (v) {
                      if (v != null) onChanged(v);
                    },
            ),
          ),
        ),
      ],
    );
  }

  Widget _courseInfoCard() {
    final course = _course;
    if (course == null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.school_rounded,
                color: AppColors.primary, size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(course.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                      letterSpacing: -0.3,
                    )),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _infoChip(course.code),
                    if (_year != null) _infoChip(_year!.name),
                    _infoChip('${course.durationYears} Years'),
                  ],
                ),
              ],
            ),
          ),
          _statusPill(course.isActive ? 'Active' : 'Inactive',
              course.isActive ? AppColors.success : AppColors.danger),
        ],
      ),
    );
  }

  Widget _infoChip(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.border),
        ),
        child: Text(text,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textMuted,
            )),
      );

  Widget _summaryRow() => Row(
        children: [
          Expanded(
              child: _summaryCard('Duration', '${_course?.durationYears ?? 0} Years',
                  Icons.schedule_rounded)),
          const SizedBox(width: 10),
          Expanded(
              child: _summaryCard(
                  'Semesters', '$_totalSemesters', Icons.layers_rounded)),
          const SizedBox(width: 10),
          Expanded(
              child: _summaryCard(
                  'Subjects', '$_totalSubjects', Icons.menu_book_rounded)),
        ],
      );

  Widget _summaryCard(String label, String value, IconData icon) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: AppColors.primary),
            const SizedBox(height: 10),
            Text(value,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.4,
                )),
            const SizedBox(height: 2),
            Text(label,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textMuted,
                  letterSpacing: 0.3,
                )),
          ],
        ),
      );

  Widget _yearCard(_YearView year) {
    final expanded = _expandedYears.contains(year.number);
    final subjectCount = year.subjectsBySemester.values
        .fold<int>(0, (a, list) => a + list.length);
    final configured = year.semesters.isNotEmpty && subjectCount > 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => setState(() {
              if (expanded) {
                _expandedYears.remove(year.number);
              } else {
                _expandedYears.add(year.number);
              }
            }),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                    ),
                    child: Text('${year.number}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                        )),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_yearName(year.number),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            )),
                        const SizedBox(height: 2),
                        Text(
                            '${year.semesters.length} semester${year.semesters.length == 1 ? '' : 's'} · $subjectCount subject${subjectCount == 1 ? '' : 's'}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textMuted,
                            )),
                      ],
                    ),
                  ),
                  _statusPill(
                      year.offering == null
                          ? 'Not Started'
                          : configured
                              ? 'Configured'
                              : 'Pending',
                      year.offering == null
                          ? AppColors.textMuted
                          : configured
                              ? AppColors.success
                              : AppColors.textMuted),
                  const SizedBox(width: 6),
                  Icon(
                      expanded
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      color: AppColors.textMuted),
                ],
              ),
            ),
          ),
          if (expanded) ...[
            Divider(height: 1, color: AppColors.border),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
              child: Column(
                children: [
                  ...year.semesters.map((s) => _semesterCard(year, s)),
                  const SizedBox(height: 4),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _addSemester(year),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(
                          year.offering == null
                              ? 'Add Semester (auto-creates offering)'
                              : 'Add Semester',
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        side: BorderSide(
                            color: AppColors.primary.withOpacity(0.5)),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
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

  Widget _semesterCard(_YearView year, Semester s) {
    final subjects =
        year.subjectsBySemester[s.id] ?? const <CourseSubject>[];
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text('S${s.semesterNumber}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: AppColors.primary,
                    )),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.name,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        )),
                    Text(
                        '${subjects.length} subject${subjects.length == 1 ? '' : 's'}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMuted,
                        )),
                  ],
                ),
              ),
              _statusPill(subjects.isNotEmpty ? 'Configured' : 'Pending',
                  subjects.isNotEmpty ? AppColors.success : AppColors.textMuted),
              IconButton(
                icon: const Icon(Icons.edit_rounded,
                    size: 18, color: AppColors.accent),
                tooltip: 'Edit',
                onPressed: () => _editSemester(year, s),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded,
                    size: 18, color: AppColors.danger),
                tooltip: 'Delete',
                onPressed: () => _deleteSemester(s),
              ),
            ],
          ),
          if (subjects.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: subjects.map((cs) => _subjectChip(cs)).toList(),
            ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _assignSubjects(year, s),
              icon: const Icon(Icons.playlist_add_rounded, size: 18),
              label: const Text('Add Subjects',
                  style: TextStyle(fontWeight: FontWeight.w800)),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: BorderSide(color: AppColors.primary.withOpacity(0.5)),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _subjectChip(CourseSubject cs) {
    final color = _typeColor(cs.subjectType);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(cs.subjectName,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: color,
              )),
          const SizedBox(width: 6),
          InkWell(
            onTap: () => _removeSubject(cs),
            child: Icon(Icons.close_rounded, size: 13, color: color),
          ),
        ],
      ),
    );
  }

  Widget _statusPill(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: color,
            )),
      );

  Widget _reloadButton() => SizedBox(
        width: double.infinity,
        height: 54,
        child: ElevatedButton.icon(
          onPressed: _reload,
          icon: const Icon(Icons.refresh_rounded, size: 20),
          label: const Text('Reload Course Structure',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            elevation: 0,
          ),
        ),
      );

  String _yearName(int y) {
    switch (y) {
      case 1:
        return 'First Year';
      case 2:
        return 'Second Year';
      case 3:
        return 'Third Year';
      case 4:
        return 'Fourth Year';
      default:
        return 'Year $y';
    }
  }

  Color _typeColor(String t) {
    switch (t.toUpperCase()) {
      case 'CORE':
        return AppColors.primary;
      case 'ELECTIVE':
        return AppColors.accent;
      case 'LANGUAGE':
        return AppColors.purple;
      default:
        return AppColors.textMuted;
    }
  }
}

/// ── View model grouping an offering's semesters + their subjects ──
class _YearView {
  final int number;
  final CourseOffering? offering;
  final List<Semester> semesters;
  final Map<String, List<CourseSubject>> subjectsBySemester;
  _YearView({
    required this.number,
    required this.offering,
    required this.semesters,
    required this.subjectsBySemester,
  });
}

void showAcademicSnackBar(BuildContext context,
    {required String message, bool isError = false}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Row(
        children: [
          Icon(isError ? Icons.error_outline_rounded : Icons.check_circle_rounded,
              color: Colors.white, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(message,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.white)),
          ),
        ],
      ),
      backgroundColor: isError ? AppColors.danger : AppColors.success,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      margin: const EdgeInsets.all(20),
      duration: const Duration(seconds: 3),
    ),
  );
}

Future<bool> showAcademicConfirmDialog(BuildContext context,
    {required String title, required String subtitle}) async {
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(title,
              style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary)),
          content: Text(subtitle,
              style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textMuted,
                  fontWeight: FontWeight.w500)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel',
                  style: TextStyle(
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.w700)),
            ),
            ElevatedButton.icon(
              onPressed: () => Navigator.pop(context, true),
              icon: const Icon(Icons.delete_forever_rounded, size: 18),
              label: const Text('Delete'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.danger,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ],
        ),
      ) ??
      false;
}

/// Add/Edit semester bottom sheet (persists via parent).
class _AddSemesterSheet extends StatefulWidget {
  final Set<int> usedNumbers;
  final String? initialName;
  final int? initialNumber;
  const _AddSemesterSheet({
    required this.usedNumbers,
    this.initialName,
    this.initialNumber,
  });

  @override
  State<_AddSemesterSheet> createState() => _AddSemesterSheetState();
}

class _AddSemesterSheetState extends State<_AddSemesterSheet> {
  late final TextEditingController _nameCtrl =
      TextEditingController(text: widget.initialName ?? '');
  late int _number = widget.initialNumber ??
      (List.generate(20, (i) => i + 1)
          .firstWhere((n) => !widget.usedNumbers.contains(n), orElse: () => 1));

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      showAcademicSnackBar(context, message: 'Enter a name', isError: true);
      return;
    }
    if (widget.usedNumbers.contains(_number)) {
      showAcademicSnackBar(context,
          message: 'Semester $_number already exists', isError: true);
      return;
    }
    Navigator.of(context).pop({'name': name, 'number': _number});
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      expand: false,
      builder: (_, controller) => Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: ListView(
          controller: controller,
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 10,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Icon(Icons.folder_rounded,
                    color: AppColors.primary, size: 20),
                const SizedBox(width: 8),
                Text(widget.initialName == null ? 'Add Semester' : 'Edit Semester',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    )),
                const Spacer(),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel',
                      style: TextStyle(color: AppColors.textMuted)),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _field(_nameCtrl, 'Semester Name', 'e.g. Semester 1'),
            const SizedBox(height: 16),
            const Text('Semester Number',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                  letterSpacing: 0.4,
                )),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: List.generate(20, (i) => i + 1).map((n) {
                final disabled = widget.usedNumbers.contains(n);
                final selected = _number == n;
                return ChoiceChip(
                  label: Text('$n'),
                  selected: selected,
                  onSelected:
                      disabled ? null : (v) => setState(() => _number = n),
                  backgroundColor: AppColors.surface,
                  selectedColor: AppColors.primary,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: selected ? Colors.white : AppColors.textMuted,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  elevation: 0,
                ),
                child: Text(widget.initialName == null
                    ? 'Add Semester'
                    : 'Save Changes',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 15)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(TextEditingController c, String label, String hint) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: 0.4)),
        const SizedBox(height: 8),
        TextField(
          controller: c,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: AppColors.textMuted),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: AppColors.border, width: 1.2),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: AppColors.border, width: 1.2),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: AppColors.primary, width: 1.5),
            ),
            filled: true,
            fillColor: AppColors.surface,
          ),
        ),
      ],
    );
  }
}

/// Subject picker bottom sheet (multi-select).
class _SubjectPickerSheet extends StatefulWidget {
  final List<Subject> subjects;
  final String semesterLabel;
  const _SubjectPickerSheet(
      {required this.subjects, required this.semesterLabel});

  @override
  State<_SubjectPickerSheet> createState() => _SubjectPickerSheetState();
}

class _SubjectPickerSheetState extends State<_SubjectPickerSheet> {
  final Set<String> _selected = {};
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final filtered = _query.isEmpty
        ? widget.subjects
        : widget.subjects
            .where((s) =>
                s.name.toLowerCase().contains(_query) ||
                s.code.toLowerCase().contains(_query))
            .toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      expand: false,
      builder: (_, controller) => Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: Column(
          children: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 10),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
              child: Row(
                children: [
                  const Icon(Icons.menu_book_rounded,
                      color: AppColors.primary, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Add Subjects to ${widget.semesterLabel}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        )),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded,
                        color: AppColors.textMuted),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Container(
              margin: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: TextField(
                onChanged: (v) => setState(() => _query = v.toLowerCase()),
                decoration: InputDecoration(
                  hintText: 'Search by name or code...',
                  hintStyle: const TextStyle(color: AppColors.textMuted),
                  border: InputBorder.none,
                  prefixIcon: const Icon(Icons.search_rounded,
                      color: AppColors.primary, size: 20),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded,
                              size: 16, color: AppColors.textMuted),
                          onPressed: () =>
                              setState(() => _query = ''),
                        )
                      : null,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
              child: Row(
                children: [
                  Text('${_selected.length} selected',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textMuted,
                      )),
                  const Spacer(),
                  if (widget.subjects.isEmpty)
                    const Text('No subjects available',
                        style:
                            TextStyle(fontSize: 12, color: AppColors.textMuted)),
                ],
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? const Center(
                      child: Text('No matching subjects',
                          style: TextStyle(color: AppColors.textMuted)))
                  : ListView.builder(
                      controller: controller,
                      itemCount: filtered.length,
                      itemBuilder: (_, i) {
                        final s = filtered[i];
                        final sel = _selected.contains(s.id);
                        return CheckboxListTile(
                          value: sel,
                          activeColor: AppColors.primary,
                          onChanged: (v) => setState(() {
                            if (v == true) {
                              _selected.add(s.id);
                            } else {
                              _selected.remove(s.id);
                            }
                          }),
                          title: Text('${s.code} – ${s.name}',
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              )),
                          subtitle: Row(
                            children: [
                              _typeBadge(s.type),
                              const SizedBox(width: 8),
                              Text('${s.credits} Credits',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textMuted,
                                    fontWeight: FontWeight.w600,
                                  )),
                            ],
                          ),
                        );
                      },
                    ),
            ),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Row(
                children: [
                  Text('${_selected.length} selected',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textMuted,
                      )),
                  const Spacer(),
                  TextButton(
                    onPressed: _selected.isEmpty
                        ? null
                        : () => setState(() => _selected.clear()),
                    child: const Text('Clear',
                        style: TextStyle(
                            color: AppColors.danger,
                            fontWeight: FontWeight.w700)),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _selected.isEmpty
                        ? null
                        : () => Navigator.of(context).pop(_selected),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      elevation: 0,
                    ),
                    child: const Text('Assign Selected',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 14)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _typeBadge(String t) {
    final color = t.toUpperCase() == 'CORE'
        ? AppColors.primary
        : t.toUpperCase() == 'ELECTIVE'
            ? AppColors.accent
            : AppColors.purple;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(t,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
            color: color,
          )),
    );
  }
}