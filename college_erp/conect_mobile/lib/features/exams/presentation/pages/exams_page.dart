import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../college_academic/data/models/academic_models.dart';
import '../../../college_academic/presentation/providers/college_academic_provider.dart';
import '../../data/exam_models.dart';
import '../../data/exam_repository.dart';
import 'exam_detail_page.dart';

class ExamsPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const ExamsPage({super.key, this.collegeId});

  @override
  ConsumerState<ExamsPage> createState() => _ExamsPageState();
}

class _ExamsPageState extends ConsumerState<ExamsPage> {
  late Future<List<Exam>> _future;
  String _filter = 'All';

  String? get _collegeId {
    final cid = widget.collegeId;
    if (cid != null && cid.isNotEmpty) return cid;
    return ref.read(authProvider).user?.collegeId;
  }

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Exam>> _load() =>
      examRepositoryProvider.list(overrideCollegeId: _collegeId);

  Future<void> _refresh() async {
    setState(() => _future = _load());
    await _future;
  }

  List<Exam> _applyFilter(List<Exam> all) {
    switch (_filter) {
      case 'Draft':
        return all.where((e) => e.status == 'DRAFT').toList();
      case 'Published':
        return all.where((e) => e.status == 'PUBLISHED').toList();
      case 'Closed':
        return all.where((e) => e.status == 'CLOSED').toList();
      default:
        return all;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: const Text('Examinations',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      ),
      floatingActionButton: _canManage()
          ? SafeArea(
              top: false,
              bottom: true,
              child: FloatingActionButton.extended(
                onPressed: _openCreate,
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.textOnPrimary,
                icon: const Icon(Icons.add_rounded),
                label: const Text('New Exam',
                    style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            )
          : null,
      body: SafeArea(
        child: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<List<Exam>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                  child: CircularProgressIndicator(color: AppColors.primary));
            }
            final all = snapshot.data ?? const [];
            final visible = _applyFilter(all);
            return ListView(
                padding: EdgeInsets.fromLTRB(
                  18, 16, 18, 16 + MediaQuery.of(context).padding.bottom,
                ),
              children: [
                _hero(all),
                const SizedBox(height: 18),
                _filters(),
                const SizedBox(height: 14),
                if (visible.isEmpty)
                  _empty()
                else
                  ...visible.map((e) => _examCard(e)),
              ],
            );
          },
        ),
      )),
    );
  }

  bool _canManage() {
    final role = ref.read(authProvider).user?.role;
    return role == 'SUPER_ADMIN' ||
        role == 'COLLEGE_ADMIN' ||
        role == 'COLLEGE_FACULTY';
  }

  Widget _hero(List<Exam> all) {
    final published = all.where((e) => e.status == 'PUBLISHED').length;
    final results = all.where((e) => e.resultStatus == 'PUBLISHED').length;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.30),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Exam Management',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.4)),
          const SizedBox(height: 4),
          Text('Plan semester exams across multiple subjects',
              style: TextStyle(
                  color: Colors.white.withOpacity(0.85), fontSize: 13)),
          const SizedBox(height: 18),
          Row(
            children: [
              _heroStat('Exams', '${all.length}'),
              const SizedBox(width: 12),
              _heroStat('Published', '$published'),
              const SizedBox(width: 12),
              _heroStat('Results', '$results'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _heroStat(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.16),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Text(value,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w900)),
            const SizedBox(height: 2),
            Text(label,
                style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  Widget _filters() {
    const items = ['All', 'Draft', 'Published', 'Closed'];
    return Wrap(
      spacing: 8,
      children: items.map((f) {
        final sel = _filter == f;
        return GestureDetector(
          onTap: () => setState(() => _filter = f),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            decoration: BoxDecoration(
              color: sel ? AppColors.primary : AppColors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                  color: sel ? AppColors.primary : AppColors.border),
            ),
            child: Text(f,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: sel ? AppColors.textOnPrimary : AppColors.textMuted)),
          ),
        );
      }).toList(),
    );
  }

  Widget _examCard(Exam e) {
    return InkWell(
      onTap: () => _openDetail(e),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.10),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.assignment_rounded,
                  color: AppColors.primary, size: 26),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(e.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary)),
                      ),
                      const SizedBox(width: 8),
                      _typeBadge(e.type),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    [
                      if (e.courseName != null && e.courseName!.isNotEmpty)
                        e.courseName!,
                      if (e.semesterName != null && e.semesterName!.isNotEmpty)
                        e.semesterName!,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMuted),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.menu_book_rounded,
                          size: 13, color: AppColors.accent),
                      const SizedBox(width: 4),
                      Text(
                          '${e.papersCount} '
                          '${e.papersCount == 1 ? 'subject' : 'subjects'}',
                          style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.accent)),
                      const SizedBox(width: 10),
                      const Icon(Icons.grade_rounded,
                          size: 13, color: AppColors.textMuted),
                      const SizedBox(width: 4),
                      Text(
                          e.resultStatus == 'PUBLISHED'
                              ? 'Results out'
                              : 'Results pending',
                          style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textMuted)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _statusChip(e.status),
          ],
        ),
      ),
    );
  }

  Widget _typeBadge(String type) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.accent.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(type,
          style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: AppColors.accent)),
    );
  }

  Widget _statusChip(String status) {
    final color = switch (status) {
      'PUBLISHED' => AppColors.success,
      'CLOSED' => AppColors.textMuted,
      _ => AppColors.warning,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(status,
          style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: color)),
    );
  }

  Widget _empty() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: const Column(
        children: [
          Icon(Icons.assignment_outlined, size: 40, color: AppColors.textMuted),
          SizedBox(height: 12),
          Text('No exams yet',
              style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary)),
          SizedBox(height: 5),
          Text('Create an exam, then add subject papers.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textMuted)),
        ],
      ),
    );
  }

  void _openDetail(Exam e) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ExamDetailPage(examId: e.id, collegeId: _collegeId),
    )).then((_) => _refresh());
  }

  Future<void> _openCreate() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => CreateExamPage(collegeId: _collegeId)),
    );
    if (created == true) _refresh();
  }
}

// ════════════════════════════════════════════════════════════
// CREATE EXAM EVENT PAGE (offering + semester + name + type)
// ════════════════════════════════════════════════════════════
class CreateExamPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const CreateExamPage({super.key, this.collegeId});

  @override
  ConsumerState<CreateExamPage> createState() => _CreateExamPageState();
}

class _CreateExamPageState extends ConsumerState<CreateExamPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();

  String _type = 'INTERNAL';
  Department? _department;
  Course? _course;
  CourseOffering? _offering;
  Semester? _semester;

  List<Department> _departments = [];
  List<Course> _courses = [];
  List<CourseOffering> _offerings = [];
  List<Semester> _semesters = [];
  bool _loading = false;
  bool _catalogLoading = true;
  bool _coursesLoading = false;
  bool _semestersLoading = false;

  String? get _collegeId {
    final cid = widget.collegeId;
    if (cid != null && cid.isNotEmpty) return cid;
    return ref.read(authProvider).user?.collegeId;
  }

  @override
  void initState() {
    super.initState();
    _loadCatalog();
  }

  Future<void> _loadCatalog() async {
    final cid = _collegeId;
    if (cid == null) {
      setState(() => _catalogLoading = false);
      return;
    }
    final academic = ref.read(collegeAcademicProvider.notifier);
    await Future.wait([
      academic.loadDepartments(cid),
      academic.loadOfferings(cid),
    ]);
    if (mounted) {
      setState(() {
        _departments = List.from(academic.departments);
        _offerings = List.from(academic.offerings);
        _catalogLoading = false;
      });
    }
  }

  Future<void> _pickDepartment(Department d) async {
    final cid = _collegeId;
    setState(() {
      _department = d;
      _course = null;
      _offering = null;
      _semester = null;
      _courses = [];
      _semesters = [];
    });
    if (cid == null) return;
    setState(() => _coursesLoading = true);
    final academic = ref.read(collegeAcademicProvider.notifier);
    await academic.loadCourses(cid, departmentId: d.id);
    if (mounted) {
      setState(() {
        _courses = List.from(academic.courses);
        _coursesLoading = false;
      });
    }
  }

  void _pickCourse(Course c) {
    setState(() {
      _course = c;
      _offering = null;
      _semester = null;
      _semesters = [];
    });
  }

  Future<void> _pickOffering(CourseOffering o) async {
    final cid = _collegeId;
    setState(() {
      _offering = o;
      _semester = null;
      _semesters = [];
    });
    if (cid == null) return;
    setState(() => _semestersLoading = true);
    final academic = ref.read(collegeAcademicProvider.notifier);
    await academic.loadSemesters(cid, courseOfferingId: o.id);
    if (mounted) {
      setState(() {
        _semesters = List.from(academic.semesters);
        _semestersLoading = false;
      });
    }
  }

  List<CourseOffering> get _courseOfferings => _course == null
      ? const []
      : _offerings.where((o) => o.courseId == _course!.id).toList();

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_department == null || _course == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Select department and class'),
      ));
      return;
    }
    if (_offering == null || _semester == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Select offering and semester'),
      ));
      return;
    }
    setState(() => _loading = true);
    try {
      await examRepositoryProvider.create({
        'name': _nameCtrl.text.trim(),
        'type': _type,
        'courseOfferingId': _offering!.id,
        'semesterId': _semester!.id,
      }, overrideCollegeId: _collegeId);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: const Text('Create Exam',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20, 16, 20, 16 + MediaQuery.of(context).padding.bottom,
          ),
          child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Add subject papers after creating the exam.',
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textMuted)),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nameCtrl,
                decoration: _dec('Exam name', 'e.g. Mid-Semester Exam'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                value: _type,
                isExpanded: true,
                decoration: _dec('Type', null),
                items: const ['INTERNAL', 'MID', 'FINAL', 'PRACTICAL',
                        'ASSIGNMENT', 'REEXAM']
                    .map((t) => DropdownMenuItem(
                        value: t,
                        child: Text(t,
                            style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600))))
                    .toList(),
                onChanged: (v) => setState(() => _type = v ?? 'INTERNAL'),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<Department>(
                value: _department,
                isExpanded: true,
                decoration: _dec('Department', null),
                hint: Text(
                    _catalogLoading ? 'Loading...' : 'Select department',
                    style: const TextStyle(
                        fontSize: 13.5, color: AppColors.textMuted)),
                items: _departments
                    .map((d) => DropdownMenuItem(
                          value: d,
                          child: Text('${d.name} (${d.code})',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600)),
                        ))
                    .toList(),
                onChanged: _catalogLoading
                    ? null
                    : (v) => v != null ? _pickDepartment(v) : null,
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<Course>(
                value: _course,
                isExpanded: true,
                decoration: _dec('Class / Course', null),
                hint: Text(
                    _department == null
                        ? 'Select department first'
                        : (_coursesLoading ? 'Loading...' : 'Select class'),
                    style: const TextStyle(
                        fontSize: 13.5, color: AppColors.textMuted)),
                items: _courses
                    .map((c) => DropdownMenuItem(
                          value: c,
                          child: Text('${c.name} (${c.code})',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600)),
                        ))
                    .toList(),
                onChanged: (_department == null || _coursesLoading)
                    ? null
                    : (v) => v != null ? _pickCourse(v) : null,
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<CourseOffering>(
                value: _offering,
                isExpanded: true,
                decoration: _dec('Academic Year / Batch', null),
                hint: Text(
                    _course == null
                        ? 'Select class first'
                        : (_courseOfferings.isEmpty
                            ? 'No offerings for this class'
                            : 'Select offering'),
                    style: const TextStyle(
                        fontSize: 13.5, color: AppColors.textMuted)),
                items: _courseOfferings
                    .map((o) => DropdownMenuItem(
                          value: o,
                          child: Text(
                              '${o.academicYearName} · ${o.yearLabel}',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600)),
                        ))
                    .toList(),
                onChanged: _courseOfferings.isEmpty
                    ? null
                    : (v) => v != null ? _pickOffering(v) : null,
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<Semester>(
                value: _semester,
                isExpanded: true,
                decoration: _dec('Semester', null),
                hint: Text(
                    _offering == null
                        ? 'Select offering first'
                        : (_semestersLoading
                            ? 'Loading...'
                            : 'Select semester'),
                    style: const TextStyle(
                        fontSize: 13.5, color: AppColors.textMuted)),
                items: _semesters
                    .map((s) => DropdownMenuItem(
                          value: s,
                          child: Text(s.name,
                              style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600)),
                        ))
                    .toList(),
                onChanged: _semesters.isEmpty
                    ? null
                    : (v) => setState(() => _semester = v),
              ),
              const SizedBox(height: 16),
              _selectionSummary(),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: _loading ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.textOnPrimary,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: _loading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                              strokeWidth: 2.4, color: Colors.white))
                      : const Text('Create Exam',
                          style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ),
      )),
    );
  }

  Widget _selectionSummary() {
    final rows = <(String, String)>[
      ('Department', _department?.name ?? '—'),
      ('Class', _course?.name ?? '—'),
      ('Academic Year', _offering?.academicYearName ?? '—'),
      ('Year of Study', _offering?.yearLabel ?? '—'),
      ('Semester', _semester?.name ?? '—'),
    ];
    final ready = _department != null &&
        _course != null &&
        _offering != null &&
        _semester != null;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ready
            ? AppColors.primary.withOpacity(0.06)
            : AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: ready ? AppColors.primary.withOpacity(0.35) : AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(ready ? Icons.check_circle_rounded : Icons.info_outline_rounded,
                  size: 16,
                  color: ready ? AppColors.primary : AppColors.textMuted),
              const SizedBox(width: 6),
              Text(ready ? 'Exam will be assigned to:' : 'Select the class details',
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: ready ? AppColors.primary : AppColors.textMuted)),
            ],
          ),
          const SizedBox(height: 8),
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  SizedBox(
                    width: 96,
                    child: Text(r.$1,
                        style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textMuted)),
                  ),
                  Expanded(
                    child: Text(r.$2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  InputDecoration _dec(String label, String? hint) => InputDecoration(
        labelText: label,
        hintText: hint,
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: AppColors.border)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: AppColors.border)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.primary, width: 2)),
      );
}