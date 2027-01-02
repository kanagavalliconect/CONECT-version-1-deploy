import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../models/lesson_plan_model.dart';
import '../providers/lesson_plan_provider.dart';

class FacultyCreateEditPage extends ConsumerStatefulWidget {
  final String collegeId;
  final LessonPlanModel? plan;
  final String? planId;
  const FacultyCreateEditPage({super.key, required this.collegeId, this.plan, this.planId});

  @override
  ConsumerState<FacultyCreateEditPage> createState() => _FacultyCreateEditPageState();
}

class _FacultyCreateEditPageState extends ConsumerState<FacultyCreateEditPage> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = true;
  bool _isSubmitting = false;

  String? _selectedAcademicYearId;
  String? _selectedCourseOfferingId;
  String? _selectedSemesterId;
  String? _selectedSubjectId;
  String? _selectedBatchDivision;

  List<TeacherAssignmentOption> _allOptions = [];
  List<TeacherAssignmentOption> _filteredCourseOfferings = [];
  List<TeacherAssignmentOption> _filteredSemesters = [];
  List<TeacherAssignmentOption> _filteredSubjects = [];
  List<String> _batchDivisions = [];

  final _topic = TextEditingController();
  final _lessonTitle = TextEditingController();
  final _unit = TextEditingController();
  final _chapter = TextEditingController();
  final _learningObjectives = TextEditingController();
  final _previousKnowledge = TextEditingController();
  final _teachingMethodology = TextEditingController();
  final _teachingAids = TextEditingController();
  final _learningMaterials = TextEditingController();
  final _classroomActivities = TextEditingController();
  final _studentActivities = TextEditingController();
  final _homework = TextEditingController();
  final _assessmentMethod = TextEditingController();
  final _expectedLearningOutcomes = TextEditingController();
  final _plannedStartDate = TextEditingController();
  final _plannedEndDate = TextEditingController();
  final _numberOfPeriods = TextEditingController();
  final _referenceMaterials = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.plan != null) {
      _populate(widget.plan!);
      setState(() => _isLoading = false);
    } else if (widget.planId != null) {
      _loadPlan(widget.planId!);
    } else {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _loadPlan(String id) async {
    try {
      final p = await ref.read(lessonPlanDetailProvider(id).future);
      if (mounted) {
        _populate(p);
        setState(() => _isLoading = false);
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _populate(LessonPlanModel p) {
    _selectedAcademicYearId = p.academicYearId;
    _selectedCourseOfferingId = p.courseOfferingId;
    _selectedSemesterId = p.semesterId;
    _selectedSubjectId = p.subjectId;
    _selectedBatchDivision = p.batchDivision;
    _topic.text = p.topic;
    _lessonTitle.text = p.lessonTitle ?? '';
    _unit.text = p.unit ?? '';
    _chapter.text = p.chapter ?? '';
    _learningObjectives.text = p.learningObjectives ?? '';
    _previousKnowledge.text = p.previousKnowledge ?? '';
    _teachingMethodology.text = p.teachingMethodology ?? '';
    _teachingAids.text = p.teachingAids ?? '';
    _learningMaterials.text = p.learningMaterials ?? '';
    _classroomActivities.text = p.classroomActivities ?? '';
    _studentActivities.text = p.studentActivities ?? '';
    _homework.text = p.homework ?? '';
    _assessmentMethod.text = p.assessmentMethod ?? '';
    _expectedLearningOutcomes.text = p.expectedLearningOutcomes ?? '';
    _plannedStartDate.text = DateFormat('yyyy-MM-dd').format(p.plannedStartDate);
    _plannedEndDate.text = DateFormat('yyyy-MM-dd').format(p.plannedEndDate);
    _numberOfPeriods.text = p.numberOfPeriods?.toString() ?? '';
    _referenceMaterials.text = p.referenceMaterials ?? '';
  }

  @override
  void dispose() {
    for (final c in [
      _topic, _lessonTitle, _unit, _chapter, _learningObjectives,
      _previousKnowledge, _teachingMethodology, _teachingAids,
      _learningMaterials, _classroomActivities, _studentActivities, _homework,
      _assessmentMethod, _expectedLearningOutcomes, _plannedStartDate, _plannedEndDate,
      _numberOfPeriods, _referenceMaterials,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _onAcademicYearChanged(String? value) {
    setState(() {
      _selectedAcademicYearId = value;
      _selectedCourseOfferingId = null;
      _selectedSemesterId = null;
      _selectedSubjectId = null;
      _filteredCourseOfferings = _allOptions
          .where((o) => o.academicYearId == value)
          .toSet()
          .toList();
      _filteredSemesters = [];
      _filteredSubjects = [];
    });
  }

  void _onCourseOfferingChanged(String? value) {
    setState(() {
      _selectedCourseOfferingId = value;
      _selectedSemesterId = null;
      _selectedSubjectId = null;
      if (value != null && _selectedAcademicYearId != null) {
        _filteredSemesters = _allOptions
            .where((o) =>
                o.courseOfferingId == value && o.academicYearId == _selectedAcademicYearId)
            .toSet()
            .toList();
      } else {
        _filteredSemesters = [];
      }
      _filteredSubjects = [];
    });
  }

  void _onSemesterChanged(String? value) {
    setState(() {
      _selectedSemesterId = value;
      _selectedSubjectId = null;
      if (value != null && _selectedCourseOfferingId != null && _selectedAcademicYearId != null) {
        _filteredSubjects = _allOptions
            .where((o) =>
                o.semesterId == value &&
                o.courseOfferingId == _selectedCourseOfferingId &&
                o.academicYearId == _selectedAcademicYearId)
            .toSet()
            .toList();
      } else {
        _filteredSubjects = [];
      }
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedAcademicYearId == null ||
        _selectedCourseOfferingId == null ||
        _selectedSemesterId == null ||
        _selectedSubjectId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select all required dropdowns'), backgroundColor: AppColors.danger),
      );
      return;
    }
    if (_isSubmitting) return;
    _isSubmitting = true;
    setState(() => _isLoading = true);
    try {
      final payload = widget.plan == null
          ? CreateLessonPlanPayload(
              academicYearId: _selectedAcademicYearId!,
              termId: null,
              courseOfferingId: _selectedCourseOfferingId!,
              semesterId: _selectedSemesterId!,
              subjectId: _selectedSubjectId!,
              batchDivision: _selectedBatchDivision,
              unit: _unit.text.trim().isEmpty ? null : _unit.text.trim(),
              chapter: _chapter.text.trim().isEmpty ? null : _chapter.text.trim(),
              topic: _topic.text.trim(),
              lessonTitle: _lessonTitle.text.trim().isEmpty ? null : _lessonTitle.text.trim(),
              learningObjectives: _learningObjectives.text.trim().isEmpty ? null : _learningObjectives.text.trim(),
              previousKnowledge: _previousKnowledge.text.trim().isEmpty ? null : _previousKnowledge.text.trim(),
              teachingMethodology: _teachingMethodology.text.trim().isEmpty ? null : _teachingMethodology.text.trim(),
              teachingAids: _teachingAids.text.trim().isEmpty ? null : _teachingAids.text.trim(),
              learningMaterials: _learningMaterials.text.trim().isEmpty ? null : _learningMaterials.text.trim(),
              classroomActivities: _classroomActivities.text.trim().isEmpty ? null : _classroomActivities.text.trim(),
              studentActivities: _studentActivities.text.trim().isEmpty ? null : _studentActivities.text.trim(),
              homework: _homework.text.trim().isEmpty ? null : _homework.text.trim(),
              assessmentMethod: _assessmentMethod.text.trim().isEmpty ? null : _assessmentMethod.text.trim(),
              expectedLearningOutcomes: _expectedLearningOutcomes.text.trim().isEmpty ? null : _expectedLearningOutcomes.text.trim(),
              plannedStartDate: _plannedStartDate.text.trim(),
              plannedEndDate: _plannedEndDate.text.trim(),
              numberOfPeriods: int.tryParse(_numberOfPeriods.text.trim()),
              referenceMaterials: _referenceMaterials.text.trim().isEmpty ? null : _referenceMaterials.text.trim(),
            )
          : UpdateLessonPlanPayload(
              id: widget.plan!.id,
              academicYearId: _selectedAcademicYearId!,
              termId: null,
              courseOfferingId: _selectedCourseOfferingId!,
              semesterId: _selectedSemesterId!,
              subjectId: _selectedSubjectId!,
              batchDivision: _selectedBatchDivision,
              unit: _unit.text.trim().isEmpty ? null : _unit.text.trim(),
              chapter: _chapter.text.trim().isEmpty ? null : _chapter.text.trim(),
              topic: _topic.text.trim(),
              lessonTitle: _lessonTitle.text.trim().isEmpty ? null : _lessonTitle.text.trim(),
              learningObjectives: _learningObjectives.text.trim().isEmpty ? null : _learningObjectives.text.trim(),
              previousKnowledge: _previousKnowledge.text.trim().isEmpty ? null : _previousKnowledge.text.trim(),
              teachingMethodology: _teachingMethodology.text.trim().isEmpty ? null : _teachingMethodology.text.trim(),
              teachingAids: _teachingAids.text.trim().isEmpty ? null : _teachingAids.text.trim(),
              learningMaterials: _learningMaterials.text.trim().isEmpty ? null : _learningMaterials.text.trim(),
              classroomActivities: _classroomActivities.text.trim().isEmpty ? null : _classroomActivities.text.trim(),
              studentActivities: _studentActivities.text.trim().isEmpty ? null : _studentActivities.text.trim(),
              homework: _homework.text.trim().isEmpty ? null : _homework.text.trim(),
              assessmentMethod: _assessmentMethod.text.trim().isEmpty ? null : _assessmentMethod.text.trim(),
              expectedLearningOutcomes: _expectedLearningOutcomes.text.trim().isEmpty ? null : _expectedLearningOutcomes.text.trim(),
              plannedStartDate: _plannedStartDate.text.trim(),
              plannedEndDate: _plannedEndDate.text.trim(),
              numberOfPeriods: int.tryParse(_numberOfPeriods.text.trim()),
              referenceMaterials: _referenceMaterials.text.trim().isEmpty ? null : _referenceMaterials.text.trim(),
            );

      if (widget.plan == null) {
        await ref.read(lessonPlanRepositoryProvider).create(payload: payload);
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Lesson plan created')));
      } else {
        await ref.read(lessonPlanRepositoryProvider).update(id: widget.plan!.id, payload: payload as UpdateLessonPlanPayload);
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Lesson plan updated')));
      }
      if (mounted) context.pop(true);
    } catch (e) {
      _isSubmitting = false;
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: $e'), backgroundColor: AppColors.danger));
      }
    }
  }

  List<DropdownMenuItem<String>> _buildYearItems() {
    final seen = <String>{};
    return _allOptions
        .where((o) => seen.add(o.academicYearId))
        .map((o) => DropdownMenuItem<String>(
              value: o.academicYearId,
              child: Text(o.academicYearName),
            ))
        .toList();
  }

  List<DropdownMenuItem<String>> _buildCourseItems() {
    final seen = <String>{};
    return _filteredCourseOfferings
        .where((o) => seen.add(o.courseOfferingId))
        .map((o) => DropdownMenuItem<String>(
              value: o.courseOfferingId,
              child: Text('${o.courseName} (${o.courseCode})  •  Year ${o.yearOfStudy}'),
            ))
        .toList();
  }

  List<DropdownMenuItem<String>> _buildSemesterItems() {
    final seen = <String>{};
    return _filteredSemesters
        .where((o) => seen.add(o.semesterId))
        .map((o) => DropdownMenuItem<String>(
              value: o.semesterId,
              child: Text('${o.semesterName}  •  Sem ${o.semesterNumber}'),
            ))
        .toList();
  }

  List<DropdownMenuItem<String>> _buildSubjectItems() {
    final seen = <String>{};
    return _filteredSubjects
        .where((o) => seen.add(o.subjectId))
        .map((o) => DropdownMenuItem<String>(
              value: o.subjectId,
              child: Text('${o.subjectName} (${o.subjectCode})'),
            ))
        .toList();
  }

  List<DropdownMenuItem<String>> _buildBatchDivisionItems() {
    return _batchDivisions
        .map((d) => DropdownMenuItem<String>(
              value: d,
              child: Text(d),
            ))
        .toList();
  }

  Widget _dropdownField({
    required String label,
    required String? value,
    required List<DropdownMenuItem<String>> items,
    required ValueChanged<String?> onChanged,
    String? hint,
    bool required = false,
    bool enabled = true,
  }) {
    final hasItems = items.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: DropdownButtonFormField<String>(
        value: hasItems && value != null && items.any((i) => i.value == value) ? value : null,
        items: items,
        onChanged: (enabled && hasItems) ? onChanged : null,
        hint: Text(hint ?? (required ? 'Select $label' : 'Select $label')),
        decoration: InputDecoration(
          labelText: label + (required ? ' *' : ''),
          filled: true,
          fillColor: AppColors.surface,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.primary)),
        ),
        validator: required ? (v) => (v == null || v.isEmpty) ? '$label is required' : null : null,
      ),
    );
  }

  Widget _textField({
    required TextEditingController controller,
    required String label,
    bool required = false,
    int maxLines = 1,
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: keyboardType,
        validator: required && maxLines == 1 ? (v) => (v == null || v.trim().isEmpty) ? '$label is required' : null : null,
        decoration: InputDecoration(
          labelText: label + (required ? ' *' : ''),
          filled: true,
          fillColor: AppColors.surface,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.primary)),
        ),
      ),
    );
  }

  Widget _dateField({
    required TextEditingController controller,
    required String label,
    bool required = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: TextFormField(
        controller: controller,
        readOnly: true,
        validator: required ? (v) => (v == null || v.trim().isEmpty) ? '$label is required' : null : null,
        onTap: () async {
          final picked = await showDatePicker(
            context: context,
            initialDate: DateTime.tryParse(controller.text) ?? DateTime.now(),
            firstDate: DateTime(2020),
            lastDate: DateTime(2035),
          );
          if (picked != null) controller.text = DateFormat('yyyy-MM-dd').format(picked);
        },
        decoration: InputDecoration(
          labelText: label + (required ? ' *' : ''),
          filled: true,
          fillColor: AppColors.surface,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.primary)),
          suffixIcon: const Icon(Icons.calendar_today, size: 20),
        ),
      ),
    );
  }

  Widget _Section({required String title}) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8, left: 4, right: 4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.primary, letterSpacing: 0.5)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.plan != null;
    final collegeId = widget.collegeId;

    final optionsAsync = ref.watch(teacherOptionsProvider(collegeId));
    final divisionsAsync = ref.watch(teacherBatchDivisionsProvider(collegeId));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(isEdit ? 'Edit Lesson Plan' : 'Create Lesson Plan'),
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textWhite,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : optionsAsync.when(
              data: (options) {
                _allOptions = options;
                if (_selectedAcademicYearId != null) {
                  _filteredCourseOfferings = _allOptions
                      .where((o) => o.academicYearId == _selectedAcademicYearId)
                      .toSet()
                      .toList();
                } else {
                  _filteredCourseOfferings = [];
                }
                if (_selectedCourseOfferingId != null && _selectedAcademicYearId != null) {
                  _filteredSemesters = _allOptions
                      .where((o) =>
                          o.courseOfferingId == _selectedCourseOfferingId && o.academicYearId == _selectedAcademicYearId)
                      .toSet()
                      .toList();
                } else {
                  _filteredSemesters = [];
                }
                if (_selectedSemesterId != null &&
                    _selectedCourseOfferingId != null &&
                    _selectedAcademicYearId != null) {
                  _filteredSubjects = _allOptions
                      .where((o) =>
                          o.semesterId == _selectedSemesterId &&
                          o.courseOfferingId == _selectedCourseOfferingId &&
                          o.academicYearId == _selectedAcademicYearId)
                      .toSet()
                      .toList();
                } else {
                  _filteredSubjects = [];
                }

                return divisionsAsync.when(
                  data: (divisions) {
                    _batchDivisions = divisions;
                    if (_allOptions.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.info_outline, size: 48, color: AppColors.textMuted),
                            const SizedBox(height: 16),
                            Text(
                              'No teaching assignments found for your account.',
                              style: const TextStyle(fontSize: 16, color: AppColors.textPrimary),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Please contact your college admin to assign you subjects.',
                              style: TextStyle(fontSize: 14, color: AppColors.textMuted),
                            ),
                          ],
                        ),
                      );
                    }
                    return Form(
                      key: _formKey,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            _Section(title: 'Basic Info'),
                            _dropdownField(
                              label: 'Academic Year',
                              value: _selectedAcademicYearId,
                              items: _buildYearItems(),
                              onChanged: _onAcademicYearChanged,
                              required: true,
                              hint: 'Choose academic year',
                            ),
                            _dropdownField(
                              label: 'Course Offering',
                              value: _selectedCourseOfferingId,
                              items: _buildCourseItems(),
                              onChanged: _onCourseOfferingChanged,
                              required: true,
                              enabled: _selectedAcademicYearId != null,
                              hint: 'Choose course',
                            ),
                            _dropdownField(
                              label: 'Semester',
                              value: _selectedSemesterId,
                              items: _buildSemesterItems(),
                              onChanged: _onSemesterChanged,
                              required: true,
                              enabled: _selectedCourseOfferingId != null,
                              hint: 'Choose semester',
                            ),
                            _dropdownField(
                              label: 'Subject',
                              value: _selectedSubjectId,
                              items: _buildSubjectItems(),
                              onChanged: (v) => setState(() => _selectedSubjectId = v),
                              required: true,
                              enabled: _selectedSemesterId != null,
                              hint: 'Choose subject',
                            ),
                            _dropdownField(
                              label: 'Batch / Division',
                              value: _selectedBatchDivision,
                              items: _buildBatchDivisionItems(),
                              onChanged: (v) => setState(() => _selectedBatchDivision = v),
                              required: false,
                              hint: 'Choose batch/division (optional)',
                            ),
                            _textField(controller: _topic, label: 'Topic *', required: true),
                            _textField(controller: _lessonTitle, label: 'Lesson Title'),
                            _textField(controller: _unit, label: 'Unit'),
                            _textField(controller: _chapter, label: 'Chapter'),
                            _dateField(controller: _plannedStartDate, label: 'Planned Start Date *', required: true),
                            _dateField(controller: _plannedEndDate, label: 'Planned End Date *', required: true),
                            _textField(controller: _numberOfPeriods, label: 'Number of Periods', keyboardType: TextInputType.number),
                            _textField(controller: _referenceMaterials, label: 'Reference Materials'),
                            _Section(title: 'Content'),
                            _textField(controller: _learningObjectives, label: 'Learning Objectives', maxLines: 3),
                            _textField(controller: _previousKnowledge, label: 'Previous Knowledge', maxLines: 3),
                            _textField(controller: _teachingMethodology, label: 'Teaching Methodology', maxLines: 3),
                            _textField(controller: _teachingAids, label: 'Teaching Aids', maxLines: 2),
                            _textField(controller: _learningMaterials, label: 'Learning Materials', maxLines: 2),
                            _textField(controller: _classroomActivities, label: 'Classroom Activities', maxLines: 3),
                            _textField(controller: _studentActivities, label: 'Student Activities', maxLines: 3),
                            _textField(controller: _homework, label: 'Homework', maxLines: 2),
                            _textField(controller: _assessmentMethod, label: 'Assessment Method', maxLines: 2),
                            _textField(controller: _expectedLearningOutcomes, label: 'Expected Learning Outcomes', maxLines: 3),
                            const SizedBox(height: 24),
                            SizedBox(
                              width: double.infinity,
                              height: 50,
                              child: ElevatedButton(
                                onPressed: _isLoading ? null : _save,
                                style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: AppColors.textWhite),
                                child: Text(isEdit ? 'Update Plan' : 'Create Plan', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                              ),
                            ),
                            const SizedBox(height: 20),
                          ],
                        ),
                      ),
                    );
                  },
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Center(child: Text('Error loading batch divisions: $e', style: const TextStyle(color: AppColors.danger))),
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error loading options: $e', style: const TextStyle(color: AppColors.danger))),
            ),
    );
  }
}
