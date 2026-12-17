import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../college_academic/data/models/academic_models.dart';
import '../../../college_academic/presentation/providers/college_academic_provider.dart';
import '../../../staff/data/models/staff_model.dart';
import '../providers/teacher_workspace_provider.dart';

/// Read-only view of the classes (batches) the signed-in teacher teaches.
/// Shows, grouped by Department → Course → Year/Semester, the real data:
/// department, course (name + code), academic year, year of study, semester
/// and the subjects taught in each class. Backed by GET teaching assignments,
/// course offerings and courses.
class TeacherMyClassesPage extends ConsumerStatefulWidget {
  const TeacherMyClassesPage({super.key});

  @override
  ConsumerState<TeacherMyClassesPage> createState() =>
      _TeacherMyClassesPageState();
}

class _ClassGroup {
  final String offeringId;
  final String courseName;
  final String courseCode;
  final String departmentName;
  final String academicYearName;
  final int yearOfStudy;
  final String semesterName;
  final List<TeachingAssignmentModel> subjects;
  const _ClassGroup({
    required this.offeringId,
    required this.courseName,
    required this.courseCode,
    required this.departmentName,
    required this.academicYearName,
    required this.yearOfStudy,
    required this.semesterName,
    required this.subjects,
  });
}

class _TeacherMyClassesPageState
    extends ConsumerState<TeacherMyClassesPage> {
  late Future<List<_ClassGroup>> _future;

  String get _staffId => ref.read(authProvider).user?.staffId ?? '';
  String? get _collegeId => ref.read(authProvider).user?.collegeId;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<_ClassGroup>> _load() async {
    final ws = ref.read(teacherWorkspaceProvider);
    final staffId = _staffId;
    if (staffId.isEmpty) return [];

    final assignments = await ws.loadAssignments(staffId);
    if (assignments.isEmpty) return [];

    // Enrich with course + department + academic year names.
    final offeringById = <String, CourseOffering>{};
    final courseById = <String, Course>{};
    final collegeId = _collegeId;
    if (collegeId != null && collegeId.isNotEmpty) {
      final academic = ref.read(collegeAcademicProviderFamily(collegeId).notifier);
      try {
        await academic.loadOfferings(collegeId);
        for (final o in academic.offerings) {
          offeringById[o.id] = o;
        }
      } catch (_) {}
      try {
        await academic.loadCourses(collegeId);
        for (final c in academic.courses) {
          courseById[c.id] = c;
        }
      } catch (_) {}
    }

    // Group by offering + semester.
    final grouped = <String, List<TeachingAssignmentModel>>{};
    for (final a in assignments) {
      final key = '${a.courseOfferingId}_${a.semesterId}';
      grouped.putIfAbsent(key, () => []).add(a);
    }

    final result = <_ClassGroup>[];
    grouped.forEach((_, list) {
      final first = list.first;
      final offering = offeringById[first.courseOfferingId];
      final course = offering != null ? courseById[offering.courseId] : null;
      result.add(_ClassGroup(
        offeringId: first.courseOfferingId,
        courseName: offering?.courseName.isNotEmpty == true
            ? offering!.courseName
            : (course?.name ?? 'Course'),
        courseCode: offering?.courseCode.isNotEmpty == true
            ? offering!.courseCode
            : (course?.code ?? ''),
        departmentName: course?.departmentName.isNotEmpty == true
            ? course!.departmentName
            : 'General',
        academicYearName: offering?.academicYearName ?? '',
        yearOfStudy: first.yearOfStudy,
        semesterName: first.semesterName,
        subjects: list,
      ));
    });

    // Sort by department, course, year, semester.
    result.sort((a, b) {
      final d = a.departmentName.compareTo(b.departmentName);
      if (d != 0) return d;
      final c = a.courseName.compareTo(b.courseName);
      if (c != 0) return c;
      final y = a.yearOfStudy.compareTo(b.yearOfStudy);
      if (y != 0) return y;
      return a.semesterName.compareTo(b.semesterName);
    });
    return result;
  }

  Future<void> _refresh() async {
    final next = _load();
    setState(() => _future = next);
    await next;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surfaceAlt,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: const Text('My Classes',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: FutureBuilder<List<_ClassGroup>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                  child: CircularProgressIndicator(color: AppColors.primary));
            }
            final groups = snapshot.data ?? const [];
            if (groups.isEmpty) return _emptyState();
            return _groupedList(groups);
          },
        ),
      ),
      ),
    );
  }

  /// Renders the classes grouped under Department section headers.
  Widget _groupedList(List<_ClassGroup> groups) {
    final rows = <Widget>[];
    String? lastDept;
    for (final g in groups) {
      if (g.departmentName != lastDept) {
        lastDept = g.departmentName;
        rows.add(_departmentHeader(g.departmentName));
      }
      rows.add(_classCard(g));
    }
    return ListView(
      padding: EdgeInsets.fromLTRB(
        16, 14, 16, 14 + MediaQuery.of(context).padding.bottom,
      ),
      children: rows,
    );
  }

  Widget _departmentHeader(String name) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 10),
      child: Row(
        children: [
          Container(
            width: 6,
            height: 18,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(name.toUpperCase(),
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                    color: AppColors.primary,
                    letterSpacing: 0.6)),
          ),
        ],
      ),
    );
  }

  Widget _classCard(_ClassGroup g) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.accent.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(Icons.menu_book_rounded,
                    color: AppColors.accent, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(g.courseName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary)),
                    const SizedBox(height: 3),
                    Text(
                      [
                        if (g.courseCode.isNotEmpty) g.courseCode,
                        'Year ${g.yearOfStudy}',
                        g.semesterName,
                      ].join(' · '),
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _pill(g.departmentName, AppColors.primary),
              _pill(_yearLabel(g.yearOfStudy), AppColors.accent),
              if (g.academicYearName.isNotEmpty)
                _pill(g.academicYearName, AppColors.success),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: AppColors.border),
          const SizedBox(height: 10),
          Text('${g.subjects.length} subject(s)',
              style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textMuted,
                  letterSpacing: 0.3)),
          const SizedBox(height: 8),
          ...g.subjects.map((s) => _subjectRow(s)),
        ],
      ),
    );
  }

  String _yearLabel(int y) {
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

  Widget _pill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text,
          style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: color)),
    );
  }

  Widget _subjectRow(TeachingAssignmentModel s) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          const Icon(Icons.menu_book_rounded,
              size: 18, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(s.subjectName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary)),
          ),
          Text(s.subjectCode,
              style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMuted)),
        ],
      ),
    );
  }

  Widget _emptyState() {
    return ListView(
      padding: const EdgeInsets.all(28),
      children: [
        const SizedBox(height: 60),
        const Icon(Icons.class_outlined,
            size: 46, color: AppColors.textMuted),
        const SizedBox(height: 14),
        const Text('No classes assigned yet',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary)),
        const SizedBox(height: 6),
        const Text(
            'Classes you teach appear here once subjects are assigned by the college.',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: AppColors.textMuted)),
      ],
    );
  }
}