import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../providers/college_academic_provider.dart';
import '../widgets/academic_widgets.dart';
import '../../data/models/academic_models.dart';

class CourseFormPage extends ConsumerStatefulWidget {
  final String collegeId;
  final Course? course; // null = create, non-null = edit
  final String? courseId; // optional ID for edit-by-id (router passes only id)

  const CourseFormPage({
    super.key,
    required this.collegeId,
    this.course,
    this.courseId,
  });

  @override
  ConsumerState<CourseFormPage> createState() => _CourseFormPageState();
}

class _CourseFormPageState extends ConsumerState<CourseFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  String? _selectedDeptId;
  String _category = 'UG';
  int _durationYears = 3;
  int _totalSemesters = 6;
  bool _isActive = true;
  bool _isSaving = false;
  bool _isLoading = false;

  final List<String> _categories = ['UG', 'PG', 'PHD'];

  @override
  void initState() {
    super.initState();
    if (widget.course != null) {
      _populate(widget.course!);
    } else if (widget.courseId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadById());
    }
    _loadDepartments();
  }

  void _populate(Course c) {
    _nameCtrl.text = c.name;
    _codeCtrl.text = c.code;
    _selectedDeptId = c.departmentId;
    _category = c.category;
    _durationYears = c.durationYears;
    _totalSemesters = c.totalSemesters;
    _isActive = c.isActive;
  }

  Future<void> _loadById() async {
    if (!mounted || widget.courseId == null) return;
    final notifier = ref.read(collegeAcademicProvider.notifier);
    if (notifier.courses.isEmpty) {
      await notifier.loadCourses(widget.collegeId);
    }
    if (!mounted) return;
    final found = notifier.courses.where((c) => c.id == widget.courseId).firstOrNull;
    if (found != null) {
      setState(() => _populate(found));
    }
  }

  Future<void> _loadDepartments() async {
    setState(() => _isLoading = true);
    try {
      await ref.read(collegeAcademicProvider.notifier).loadDepartments(widget.collegeId);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedDeptId == null) {
      showAcademicSnackBar(context, message: 'Please select a department', isError: true);
      return;
    }
    setState(() => _isSaving = true);

    final notifier = ref.read(collegeAcademicProvider.notifier);
    final isEdit = widget.course != null || widget.courseId != null;
    final courseId = widget.course?.id ?? widget.courseId;
    bool ok;
    if (!isEdit) {
      ok = (await notifier.createCourse(
        collegeId: widget.collegeId,
        departmentId: _selectedDeptId!,
        name: _nameCtrl.text.trim(),
        code: _codeCtrl.text.trim().toUpperCase(),
        category: _category,
        durationYears: _durationYears,
        totalSemesters: _totalSemesters,
      )) != null;
    } else {
      ok = await notifier.updateCourse(
        collegeId: widget.collegeId,
        courseId: courseId!,
        name: _nameCtrl.text.trim(),
        code: _codeCtrl.text.trim().toUpperCase(),
        category: _category,
        durationYears: _durationYears,
        totalSemesters: _totalSemesters,
        isActive: _isActive,
      );
    }

    if (mounted) {
      setState(() => _isSaving = false);
      if (ok) {
        showAcademicSnackBar(context,
            message: isEdit ? 'Course updated' : 'Course created');
        context.pop(true);
      } else {
        showAcademicSnackBar(context, message: 'Save failed', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.course != null || widget.courseId != null;
    final notifier = ref.read(collegeAcademicProvider.notifier);
    final departments = notifier.departments;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(isEdit ? 'Edit Course' : 'Add Course',
            style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.5)),
        centerTitle: false,
        elevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
      ),
      body: SafeArea(
        child: _isLoading
          ? const AcademicLoadingState(message: 'Loading departments…')
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  AcademicFormField(
                    controller: _nameCtrl,
                    label: 'Course Name',
                    hint: 'e.g. B.Sc Computer Science',
                    icon: Icons.school_rounded,
                    validator: (v) => v == null || v.trim().isEmpty ? 'Name is required' : null,
                  ),
                  const SizedBox(height: 16),
                  AcademicFormField(
                    controller: _codeCtrl,
                    label: 'Course Code',
                    hint: 'e.g. BSC-CS',
                    icon: Icons.qr_code_rounded,
                    validator: (v) => v == null || v.trim().isEmpty ? 'Code is required' : null,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9\-]')),
                    ],
                  ),
                  const SizedBox(height: 16),
                  AcademicDropdown<Department>(
                    label: 'Department',
                    value: departments.firstWhereOrNull((d) => d.id == _selectedDeptId),
                    items: departments,
                    labelBuilder: (d) => '${d.name} (${d.code})',
                    onChanged: (v) => setState(() => _selectedDeptId = v?.id),
                    icon: Icons.departure_board_rounded,
                    validator: (v) => v == null ? 'Please select a department' : null,
                  ),
                  const SizedBox(height: 16),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Category',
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
                        children: _categories.map((cat) {
                          final selected = _category == cat;
                          return ChoiceChip(
                            label: Text(cat,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: selected ? Colors.white : AppColors.textMuted,
                                )),
                            selected: selected,
                            onSelected: (v) => setState(() => _category = cat),
                            backgroundColor: AppColors.surface,
                            selectedColor: _catColor(cat),
                            labelStyle: const TextStyle(fontSize: 12),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Duration (Years)',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary,
                                  letterSpacing: 0.4,
                                )),
                            const SizedBox(height: 8),
                            Container(
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppColors.border, width: 1.2),
                              ),
                              child: DropdownButton<int>(
                                value: _durationYears,
                                isExpanded: true,
                                underline: const SizedBox(),
                                items: List.generate(7, (i) => i + 1)
                                    .map((y) => DropdownMenuItem<int>(
                                          value: y,
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 14),
                                            child: Text('$y year${y != 1 ? 's' : ''}',
                                                style: const TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppColors.textPrimary,
                                                )),
                                          ),
                                        ))
                                    .toList(),
                                onChanged: (v) => setState(() => _durationYears = v!),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Total Semesters',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary,
                                  letterSpacing: 0.4,
                                )),
                            const SizedBox(height: 8),
                            Container(
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppColors.border, width: 1.2),
                              ),
                              child: DropdownButton<int>(
                                value: _totalSemesters,
                                isExpanded: true,
                                underline: const SizedBox(),
                                items: List.generate(12, (i) => i + 1)
                                    .map((s) => DropdownMenuItem<int>(
                                          value: s,
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 14),
                                            child: Text('Semester $s',
                                                style: const TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppColors.textPrimary,
                                                )),
                                          ),
                                        ))
                                    .toList(),
                                onChanged: (v) => setState(() => _totalSemesters = v!),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  AcademicCard(
                    bordered: false,
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        const Text('Active',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            )),
                        const Spacer(),
                        Switch(
                          value: _isActive,
                          onChanged: (v) => setState(() => _isActive = v),
                          activeColor: AppColors.primary,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 30),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _isSaving ? null : _save,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        elevation: 0,
                      ),
                      child: _isSaving
                          ? const SizedBox(
                              width: 20, height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2.5,
                              ),
                            )
                          : Text(isEdit ? 'Update Course' : 'Create Course',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                              )),
                    ),
                  ),
                ],
              ),
            ),
          ),
    );
  }

  Color _catColor(String category) {
    switch (category.toUpperCase()) {
      case 'UG': return AppColors.primary;
      case 'PG': return AppColors.accent;
      case 'PHD': return AppColors.purple;
      default: return AppColors.textMuted;
    }
  }
}

extension _IterableHelper<T> on Iterable<T> {
  T? firstWhereOrNull(bool Function(T) test) {
    for (final element in this) {
      if (test(element)) return element;
    }
    return null;
  }
}
