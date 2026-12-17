import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../college_academic/data/models/academic_models.dart';
import '../../../college_academic/data/repositories/college_academic_repository.dart';
import '../../../college_academic/presentation/widgets/academic_widgets.dart';
import '../../../student/data/models/student_model.dart';
import '../providers/student_provider.dart';

/// Class-wise student directory body (no Scaffold/AppBar) so it can be embedded
/// either inside the Student Management tab or the standalone page below.
///
/// Pick a Department → Class (Course) → Semester and it shows every student in
/// that exact class with their full record. Tapping a student opens the shared
/// student detail page. Backed by the existing
/// `GET /students?department=&course=&semester=` endpoint (no backend change).
class ClassWiseStudentsBody extends ConsumerStatefulWidget {
  final String? collegeId;
  const ClassWiseStudentsBody({super.key, this.collegeId});

  @override
  ConsumerState<ClassWiseStudentsBody> createState() =>
      _ClassWiseStudentsBodyState();
}

class _ClassWiseStudentsBodyState extends ConsumerState<ClassWiseStudentsBody> {
  final _repo = CollegeAcademicRepository.instance;

  List<Department> _departments = [];
  List<Course> _courses = [];
  bool _loadingDepts = true;

  Department? _dept;
  Course? _course;
  int? _semester;

  String get _collegeId =>
      widget.collegeId ?? ref.read(authProvider).user?.collegeId ?? '';

  @override
  void initState() {
    super.initState();
    _loadDepartments();
  }

  Future<void> _loadDepartments() async {
    setState(() {
      _loadingDepts = true;
    });
    try {
      final list = await _repo.getDepartments(_collegeId);
      if (!mounted) return;
      setState(() {
        _departments = list;
        _loadingDepts = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingDepts = false;
      });
    }
  }

  void _reset() {
    setState(() {
      _dept = null;
      _course = null;
      _semester = null;
      _courses = [];
    });
  }

  bool get _ready => _dept != null && _course != null && _semester != null;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _selectionCard(),
          Expanded(child: _results()),
        ],
      ),
    );
  }

  // ── COMPACT FILTER BAR (opens a popup) ──────────────────────────
  Widget _selectionCard() {
    final ready = _ready;
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 12, 18, 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.10),
              borderRadius: BorderRadius.circular(9),
            ),
            child: const Icon(Icons.account_tree_rounded,
                color: AppColors.primary, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Filter by class',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  ready
                      ? '${_dept!.name}  •  ${_course!.name}  •  Sem ${_semester}'
                      : 'Choose department, class & semester',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          if (ready)
            IconButton(
              tooltip: 'Reset',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.filter_alt_off_rounded,
                  size: 19, color: AppColors.textMuted),
              onPressed: _reset,
            ),
          const SizedBox(width: 4),
          FilledButton.icon(
            onPressed: _openFilterSheet,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.textWhite,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            icon: const Icon(Icons.tune, size: 16),
            label: Text(ready ? 'Change' : 'Select'),
          ),
        ],
      ),
    );
  }

  // ── POPUP: Department → Class → Semester ────────────────────────
  Future<void> _openFilterSheet() async {
    if (_loadingDepts) return;
    if (_collegeId.isEmpty) {
      _toast('No college context found for this account.');
      return;
    }
    if (_departments.isEmpty) {
      _toast('No departments configured yet. Add them under Academic Management.');
      return;
    }

    Department? tDept = _dept;
    Course? tCourse = _course;
    int? tSem = _semester;
    List<Course> tCourses = _courses;
    bool tLoadingCourses = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return Padding(
          padding:
              EdgeInsets.only(bottom: MediaQuery.of(sheetCtx).viewInsets.bottom),
          child: Container(
            decoration: const BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
            child: StatefulBuilder(
              builder: (sheetCtx, setSheet) {
                final canApply =
                    tDept != null && tCourse != null && tSem != null;
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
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
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        const Icon(Icons.account_tree_rounded,
                            size: 18, color: AppColors.primary),
                        const SizedBox(width: 8),
                        const Text(
                          'Select class',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const Spacer(),
                        if (tDept != null || tCourse != null || tSem != null)
                          TextButton(
                            onPressed: () => setSheet(() {
                              tDept = null;
                              tCourse = null;
                              tSem = null;
                              tCourses = [];
                            }),
                            child: const Text('Clear'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    AcademicDropdown<Department>(
                      label: 'DEPARTMENT',
                      icon: Icons.departure_board_rounded,
                      value: tDept,
                      items: _departments,
                      labelBuilder: (d) => d.name,
                      onChanged: (d) async {
                        setSheet(() {
                          tDept = d;
                          tCourse = null;
                          tSem = null;
                          tCourses = [];
                          tLoadingCourses = d != null;
                        });
                        if (d == null) return;
                        try {
                          final list = await _repo.getCourses(_collegeId,
                              departmentId: d.id);
                          setSheet(() {
                            tCourses = list;
                            tLoadingCourses = false;
                          });
                        } catch (_) {
                          setSheet(() => tLoadingCourses = false);
                        }
                      },
                    ),
                    const SizedBox(height: 14),
                    if (tLoadingCourses)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: Center(
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2.2),
                          ),
                        ),
                      )
                    else
                      AcademicDropdown<Course>(
                        label: 'CLASS / COURSE',
                        icon: Icons.menu_book_rounded,
                        value: tCourse,
                        items: tCourses,
                        labelBuilder: (c) => c.name,
                        onChanged: (c) => setSheet(() {
                          tCourse = c;
                          tSem = null;
                        }),
                      ),
                    if (tCourse != null) ...[
                      const SizedBox(height: 14),
                      _sheetSemesterField(
                        total: tCourse!.totalSemesters,
                        value: tSem,
                        onChanged: (v) => setSheet(() => tSem = v),
                      ),
                    ],
                    const SizedBox(height: 20),
                    SizedBox(
                      height: 50,
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: canApply
                            ? () {
                                setState(() {
                                  _dept = tDept;
                                  _course = tCourse;
                                  _semester = tSem;
                                  _courses = tCourses;
                                });
                                Navigator.pop(sheetCtx);
                              }
                            : null,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.textWhite,
                          disabledBackgroundColor:
                              AppColors.primary.withOpacity(0.4),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                        child: const Text(
                          'Show students',
                          style: TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 15),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _sheetSemesterField({
    required int total,
    required int? value,
    required ValueChanged<int?> onChanged,
  }) {
    final items = List<int>.generate(total, (i) => i + 1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: const [
            Icon(Icons.layers_rounded, size: 14, color: AppColors.textMuted),
            SizedBox(width: 6),
            Text(
              'SEMESTER',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: 0.4,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border, width: 1.2),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<int>(
              value: value,
              isExpanded: true,
              hint: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 14),
                child: Text(
                  'Select Semester',
                  style: TextStyle(fontSize: 14, color: AppColors.textMuted),
                ),
              ),
              items: items
                  .map((n) => DropdownMenuItem<int>(
                        value: n,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Text(
                            'Semester $n',
                            style: const TextStyle(
                              fontSize: 14,
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ))
                  .toList(),
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg)),
    );
  }

  // ── RESULTS ─────────────────────────────────────────────────────
  Widget _results() {
    if (!_ready) {
      return _emptyState(
        icon: Icons.playlist_add_rounded,
        title: 'Select a class to view students',
        subtitle:
            'Pick a department, class and semester above to list every student in that class.',
      );
    }
    final filter = (
      department: _dept!.name,
      course: _course!.name,
      semester: _semester!,
    );
    return _ClassResults(filter: filter);
  }

  Widget _emptyState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 42, color: AppColors.primary),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.5,
                color: AppColors.textMuted,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Watches [classStudentsProvider] for the given filter and renders the list.
class _ClassResults extends ConsumerWidget {
  final ClassFilter filter;
  const _ClassResults({required this.filter});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(classStudentsProvider(filter));
    return async.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      ),
      error: (e, _) => Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: AppColors.danger.withOpacity(0.10),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.error_outline_rounded,
                    color: AppColors.danger, size: 38),
              ),
              const SizedBox(height: 14),
              const Text(
                'Failed to load students',
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                e.toString(),
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () =>
                    ref.invalidate(classStudentsProvider(filter)),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Retry'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.textWhite,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ],
          ),
        ),
      ),
      data: (result) {
        final students = result.students;
        if (students.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.08),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.person_off_rounded,
                        size: 44, color: AppColors.primary),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'No students in this class',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 7),
                  const Text(
                    'There are no students enrolled for the selected department, class and semester.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textMuted,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          );
        }
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 4),
              child: Row(
                children: [
                  Text(
                    '${result.total} student${result.total == 1 ? '' : 's'}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: EdgeInsets.fromLTRB(
                  20, 4, 20, 16 + MediaQuery.of(context).padding.bottom,
                ),
                itemCount: students.length,
                itemBuilder: (_, i) => _StudentTile(s: students[i]),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _StudentTile extends StatelessWidget {
  final StudentModel s;
  const _StudentTile({required this.s});

  Color get _statusColor {
    switch (s.status.toUpperCase()) {
      case 'ACTIVE':
        return AppColors.success;
      case 'ON_LEAVE':
        return AppColors.warning;
      case 'SUSPENDED':
        return AppColors.danger;
      case 'GRADUATED':
        return AppColors.accent;
      default:
        return AppColors.textMuted;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2B1A20).withOpacity(0.05),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => context.push('/students/detail/${s.id}'),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [_statusColor, _statusColor.withOpacity(0.35)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: CircleAvatar(
                    radius: 24,
                    backgroundColor: AppColors.primary.withOpacity(0.1),
                    backgroundImage:
                        s.photoUrl != null ? NetworkImage(s.photoUrl!) : null,
                    child: s.photoUrl == null
                        ? const Icon(Icons.person_rounded,
                            color: AppColors.primary, size: 24)
                        : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                          letterSpacing: -0.2,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 2,
                        children: [
                          if (s.rollNumber != null && s.rollNumber!.isNotEmpty)
                            _chip(Icons.confirmation_number_rounded,
                                'Roll ${s.rollNumber}', AppColors.primary),
                          _chip(Icons.badge_outlined, s.studentId,
                              AppColors.textMuted),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: _statusColor.withOpacity(0.10),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              s.status.replaceAll('_', ' '),
                              style: TextStyle(
                                color: _statusColor,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (s.email != null && s.email!.isNotEmpty)
                            Expanded(
                              child: Text(
                                s.email!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  width: 26,
                  height: 26,
                  decoration: const BoxDecoration(
                    color: AppColors.background,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.arrow_forward_ios_rounded,
                      size: 11, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _chip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// Standalone page wrapper around [ClassWiseStudentsBody] for entry points that
/// push a dedicated route (student list app-bar action, module tile).
class ClassWiseStudentsPage extends ConsumerWidget {
  final String? collegeId;
  const ClassWiseStudentsPage({super.key, this.collegeId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: AppColors.textOnPrimary,
        backgroundColor: AppColors.primary,
        title: const Text(
          'Class-wise Students',
          style: TextStyle(
            color: AppColors.textWhite,
            fontWeight: FontWeight.w800,
            fontSize: 18,
            letterSpacing: -0.3,
          ),
        ),
        flexibleSpace: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppColors.primary,
                Color.lerp(AppColors.primary, Colors.black, 0.3)!,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
      ),
      body: ClassWiseStudentsBody(collegeId: collegeId),
    );
  }
}