import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../college_academic/data/models/academic_models.dart';
import '../../../college_academic/presentation/providers/college_academic_provider.dart';
import '../../data/models/staff_model.dart';
import '../providers/staff_provider.dart';

class TeacherAssignmentPage extends ConsumerStatefulWidget {
  final String staffId;
  final String staffName;
  final String? collegeId;

  const TeacherAssignmentPage({
    super.key,
    required this.staffId,
    required this.staffName,
    this.collegeId,
  });

  @override
  ConsumerState<TeacherAssignmentPage> createState() =>
      _TeacherAssignmentPageState();
}

class _TeacherAssignmentPageState extends ConsumerState<TeacherAssignmentPage> {
  String? _collegeId;
  bool _loading = true;

  List<CourseOffering> _offerings = [];
  CourseOffering? _offering;

  List<Semester> _semesters = [];
  Semester? _semester;

  List<CourseSubject> _courseSubjects = [];
  List<TeachingAssignmentModel> _assignments = [];
  List<TeachingAssignmentModel> _semesterAssignments = [];

  bool _assigning = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String? _resolveCollegeId() {
    if (widget.collegeId != null && widget.collegeId!.isNotEmpty) {
      return widget.collegeId;
    }
    final schoolId = ref.read(authProvider).user?.collegeId;
    if (schoolId != null && schoolId.isNotEmpty) return schoolId;
    return null;
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    _collegeId = _resolveCollegeId();
    final academic = ref.read(collegeAcademicProvider.notifier);
    final repo = ref.read(staffRepositoryProvider);

    try {
      if (_collegeId != null) {
        await academic.loadOfferings(_collegeId!);
        _offerings = academic.offerings;
      }
      _assignments = await repo.listTeachingAssignments(staffId: widget.staffId);
    } catch (_) {
      // surfaced via empty states
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _reloadAssignments() async {
    final repo = ref.read(staffRepositoryProvider);
    _assignments = await repo.listTeachingAssignments(staffId: widget.staffId);
    if (_offering != null && _semester != null) {
      try {
        _semesterAssignments = await repo.listTeachingAssignments(
          courseOfferingId: _offering!.id,
          semesterId: _semester!.id,
        );
      } catch (_) {}
    }
    if (mounted) setState(() {});
  }

  Future<void> _onOffering(CourseOffering? offering) async {
    setState(() {
      _offering = offering;
      _semester = null;
      _semesters = [];
      _courseSubjects = [];
    });
    if (offering == null || _collegeId == null) return;
    final academic = ref.read(collegeAcademicProvider.notifier);
    await academic.loadSemesters(_collegeId!, courseOfferingId: offering.id);
    if (mounted) {
      setState(() {
        _semesters = academic.semesters;
        _semesterAssignments = [];
      });
    }
  }

  Future<void> _onSemester(Semester? semester) async {
    setState(() {
      _semester = semester;
      _courseSubjects = [];
      _semesterAssignments = [];
    });
    if (semester == null || _offering == null || _collegeId == null) return;
    final academic = ref.read(collegeAcademicProvider.notifier);
    final repo = ref.read(staffRepositoryProvider);
    await academic.loadCourseSubjects(
      collegeId: _collegeId!,
      courseOfferingId: _offering!.id,
      semesterId: semester.id,
    );
    List<TeachingAssignmentModel> taken = [];
    try {
      taken = await repo.listTeachingAssignments(
        courseOfferingId: _offering!.id,
        semesterId: semester.id,
      );
    } catch (_) {}
    if (mounted) {
      setState(() {
        _courseSubjects = academic.courseSubjects;
        _semesterAssignments = taken;
      });
    }
  }

  TeachingAssignmentModel? _assignmentFor(String subjectId) {
    if (_offering == null || _semester == null) return null;
    for (final a in _semesterAssignments) {
      if (a.subjectId == subjectId &&
          a.courseOfferingId == _offering!.id &&
          a.semesterId == _semester!.id) {
        return a;
      }
    }
    return null;
  }

  bool _isAssigned(String subjectId) {
    return _assignmentFor(subjectId)?.staffId == widget.staffId;
  }

  Future<void> _assign(CourseSubject cs) async {
    if (_offering == null || _semester == null) return;
    setState(() => _assigning = true);
    final repo = ref.read(staffRepositoryProvider);
    try {
      await repo.createTeachingAssignment({
        'staffId': widget.staffId,
        'courseOfferingId': _offering!.id,
        'semesterId': _semester!.id,
        'subjectId': cs.subjectId,
      });
      await _reloadAssignments();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${cs.subjectName} assigned'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Assign failed: $e'),
            backgroundColor: AppColors.danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _assigning = false);
    }
  }

  Future<void> _unassign(TeachingAssignmentModel a) async {
    final repo = ref.read(staffRepositoryProvider);
    try {
      await repo.deleteTeachingAssignment(a.id);
      await _reloadAssignments();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${a.subjectName} removed'),
            backgroundColor: AppColors.textMuted,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Remove failed: $e'),
            backgroundColor: AppColors.danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Assign Subjects',
                style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                    letterSpacing: -0.5),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
            Text(widget.staffName,
                style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                    color: AppColors.textMuted),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
          ],
        ),
        centerTitle: false,
        elevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
      ),
      body: SafeArea(
        child: _loading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.primary))
            : _collegeId == null
                ? _empty('No college context',
                    'Open this from a college staff record so subjects can be loaded.')
                : _buildContent(),
      ),
    );
  }

  Widget _buildContent() {
    return ListView(
      padding: EdgeInsets.fromLTRB(
        20, 16, 20, 16 + MediaQuery.of(context).padding.bottom,
      ),
      children: [
        // ── Select class ──
        const _Label('Select Class'),
        const SizedBox(height: 10),
        _offeringDropdown(),
        if (_offering != null) ...[
          const SizedBox(height: 14),
          const _Label('Semester'),
          const SizedBox(height: 10),
          _semesterChips(),
        ],
        const SizedBox(height: 22),

        // ── Subjects ──
        if (_offering == null)
          _empty('Pick a course offering',
              'Choose an offering above to load its semesters.')
        else if (_semester == null)
          _empty('Pick a semester',
              'Choose a semester to see its subjects.')
        else if (_courseSubjects.isEmpty)
          _empty('No subjects in this semester',
              'Assign subjects to this semester first (Course Offering → 📚 Assign Subjects).')
        else
          ..._subjectList(),

        const SizedBox(height: 30),

        // ── Current assignments (all) ──
        if (_assignments.isNotEmpty) ...[
          const _Label('Assigned to this teacher'),
          const SizedBox(height: 10),
          ..._assignments.map(_assignmentCard),
        ],
      ],
    );
  }

  Widget _offeringDropdown() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: _box(),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<CourseOffering>(
          isExpanded: true,
          value: _offering,
          hint: const Text('Select course offering',
              style: TextStyle(fontSize: 14, color: AppColors.textMuted)),
          items: _offerings
              .map((o) => DropdownMenuItem(
                    value: o,
                    child: Text('${o.courseName} · ${o.yearLabel}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 13.5, fontWeight: FontWeight.w600)),
                  ))
              .toList(),
          onChanged: _onOffering,
        ),
      ),
    );
  }

  Widget _semesterChips() {
    if (_semesters.isEmpty) {
      return const Text('No semesters for this offering',
          style: TextStyle(color: AppColors.textMuted, fontSize: 13));
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _semesters.map((s) {
        final selected = _semester?.id == s.id;
        return ChoiceChip(
          label: Text(s.semesterLabel),
          selected: selected,
          onSelected: (_) => _onSemester(s),
          selectedColor: AppColors.primary,
          labelStyle: TextStyle(
            color: selected ? Colors.white : AppColors.textPrimary,
            fontWeight: FontWeight.w700,
            fontSize: 12.5,
          ),
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: AppColors.border),
          ),
        );
      }).toList(),
    );
  }

  List<Widget> _subjectList() {
    return _courseSubjects.map((cs) {
      final existing = _assignmentFor(cs.subjectId);
      final mine = existing?.staffId == widget.staffId;
      final takenByOther = existing != null && !mine;
      final accent = mine
          ? AppColors.success
          : takenByOther
              ? AppColors.warning
              : AppColors.primary;
      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: accent.withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                mine
                    ? Icons.check_circle_rounded
                    : takenByOther
                        ? Icons.person_pin_rounded
                        : Icons.menu_book_rounded,
                color: accent,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(cs.subjectName,
                      style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary)),
                  const SizedBox(height: 3),
                  Text('${cs.subjectCode} · ${cs.subjectType}',
                      style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMuted)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            if (mine)
              _AssignedBadge(
                onRemove: () {
                  final a = existing!;
                  _unassign(a);
                },
              )
            else if (takenByOther)
              _TakenBadge(name: existing!.staffName)
            else
              ElevatedButton.icon(
                onPressed: _assigning ? null : () => _assign(cs),
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text('Assign',
                    style:
                        TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
          ],
        ),
      );
    }).toList();
  }

  Widget _assignmentCard(TeachingAssignmentModel a) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.success.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.event_available_rounded,
                color: AppColors.success, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a.subjectName,
                    style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary)),
                const SizedBox(height: 3),
                Text(
                    '${a.subjectCode} · Year ${a.yearOfStudy} · ${a.semesterName}',
                    style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMuted)),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close_rounded,
                size: 20, color: AppColors.danger),
            tooltip: 'Remove',
            onPressed: () => _unassign(a),
          ),
        ],
      ),
    );
  }

  Widget _empty(String title, String subtitle) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          const Icon(Icons.info_outline_rounded,
              size: 34, color: AppColors.textMuted),
          const SizedBox(height: 12),
          Text(title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary)),
          const SizedBox(height: 6),
          Text(subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textMuted)),
        ],
      ),
    );
  }

  BoxDecoration _box() => BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      );
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);
  @override
  Widget build(BuildContext context) {
    return Text(text.toUpperCase(),
        style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: AppColors.textMuted,
            letterSpacing: 0.6));
  }
}

class _AssignedBadge extends StatelessWidget {
  final VoidCallback onRemove;
  const _AssignedBadge({required this.onRemove});
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: AppColors.success.withOpacity(0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.check_rounded, size: 15, color: AppColors.success),
              SizedBox(width: 4),
              Text('Assigned',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.success)),
            ],
          ),
        ),
        const SizedBox(width: 6),
        InkWell(
          onTap: onRemove,
          borderRadius: BorderRadius.circular(8),
          child: const Padding(
            padding: EdgeInsets.all(4),
            child: Icon(Icons.close_rounded, size: 18, color: AppColors.danger),
          ),
        ),
      ],
    );
  }
}

class _TakenBadge extends StatelessWidget {
  final String name;
  const _TakenBadge({required this.name});
  @override
  Widget build(BuildContext context) {
    final short = name.trim().split(' ').first;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.warning.withOpacity(0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.lock_rounded, size: 14, color: AppColors.warning),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              'By $short',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: AppColors.warning),
            ),
          ),
        ],
      ),
    );
  }
}