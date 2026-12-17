import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../providers/college_academic_provider.dart';
import '../widgets/academic_widgets.dart';
import '../../data/models/academic_models.dart';

class CurriculumFormPage extends ConsumerStatefulWidget {
  final String collegeId;
  final CurriculumItem? curriculum;
  final String? curriculumId;

  const CurriculumFormPage({
    super.key,
    required this.collegeId,
    this.curriculum,
    this.curriculumId,
  });

  @override
  ConsumerState<CurriculumFormPage> createState() => _CurriculumFormPageState();
}

class _CurriculumFormPageState extends ConsumerState<CurriculumFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _curriculumCodeCtrl = TextEditingController();
  final _regulationCtrl = TextEditingController();
  final _effectiveFromBatchCtrl = TextEditingController();
  final _effectiveToBatchCtrl = TextEditingController();
  final _numberOfYearsCtrl = TextEditingController();
  final _totalSemestersCtrl = TextEditingController();
  final _versionCtrl = TextEditingController();
  String? _selectedCourseId;
  String _status = 'ACTIVE';
  bool _isSaving = false;
  String _error = '';
  bool _isLoadingCourses = true;

  List<Course> _courses = [];

  @override
  void initState() {
    super.initState();
    if (widget.curriculum != null) {
      _nameCtrl.text = widget.curriculum!.name;
      _curriculumCodeCtrl.text = widget.curriculum!.curriculumCode;
      _regulationCtrl.text = widget.curriculum!.regulation;
      _effectiveFromBatchCtrl.text = widget.curriculum!.effectiveFromBatch;
      _effectiveToBatchCtrl.text = widget.curriculum!.effectiveToBatch ?? '';
      _numberOfYearsCtrl.text = widget.curriculum!.numberOfYears.toString();
      _totalSemestersCtrl.text = widget.curriculum!.totalSemesters.toString();
      _versionCtrl.text = widget.curriculum!.version;
      _selectedCourseId = widget.curriculum!.courseId;
      _status = widget.curriculum!.status;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadData());
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    setState(() => _isLoadingCourses = true);
    try {
      final notifier = ref.read(collegeAcademicProvider.notifier);
      await notifier.loadCourses(widget.collegeId);
      // If editing by ID (no curriculum object passed), load curriculums and find the match
      if (widget.curriculum == null && widget.curriculumId != null) {
        await notifier.loadCurriculums(widget.collegeId);
        final found = notifier.curriculums.firstWhereOrNull(
          (c) => c.id == widget.curriculumId,
        );
        if (found != null && mounted) {
          setState(() {
            _nameCtrl.text = found.name;
            _curriculumCodeCtrl.text = found.curriculumCode;
            _regulationCtrl.text = found.regulation;
            _effectiveFromBatchCtrl.text = found.effectiveFromBatch;
            _effectiveToBatchCtrl.text = found.effectiveToBatch ?? '';
            _numberOfYearsCtrl.text = found.numberOfYears.toString();
            _totalSemestersCtrl.text = found.totalSemesters.toString();
            _versionCtrl.text = found.version;
            _selectedCourseId = found.courseId;
            _status = found.status;
          });
        }
      }
      if (!mounted) return;
      _courses = notifier.courses;
      setState(() {});
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _isLoadingCourses = false);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _curriculumCodeCtrl.dispose();
    _regulationCtrl.dispose();
    _effectiveFromBatchCtrl.dispose();
    _effectiveToBatchCtrl.dispose();
    _numberOfYearsCtrl.dispose();
    _totalSemestersCtrl.dispose();
    _versionCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedCourseId == null) {
      showAcademicSnackBar(context, message: 'Please select a course', isError: true);
      return;
    }
    setState(() => _isSaving = true);

    final notifier = ref.read(collegeAcademicProvider.notifier);
    bool ok;
    if (widget.curriculum == null) {
      ok = (await notifier.createCurriculum(
        collegeId: widget.collegeId,
        courseId: _selectedCourseId!,
        name: _nameCtrl.text.trim(),
        curriculumCode: _curriculumCodeCtrl.text.trim().toUpperCase(),
        regulation: _regulationCtrl.text.trim(),
        effectiveFromBatch: _effectiveFromBatchCtrl.text.trim(),
        effectiveToBatch: _effectiveToBatchCtrl.text.trim().isEmpty
            ? null
            : _effectiveToBatchCtrl.text.trim(),
        numberOfYears: int.tryParse(_numberOfYearsCtrl.text) ?? 1,
        totalSemesters: int.tryParse(_totalSemestersCtrl.text) ?? 1,
        version: _versionCtrl.text.trim(),
        status: _status,
      )) != null;
    } else {
      ok = await notifier.updateCurriculum(
        widget.collegeId,
        widget.curriculum!.id,
        name: _nameCtrl.text.trim(),
        curriculumCode: _curriculumCodeCtrl.text.trim().toUpperCase(),
        regulation: _regulationCtrl.text.trim(),
        effectiveFromBatch: _effectiveFromBatchCtrl.text.trim(),
        effectiveToBatch: _effectiveToBatchCtrl.text.trim().isEmpty
            ? null
            : _effectiveToBatchCtrl.text.trim(),
        numberOfYears: int.tryParse(_numberOfYearsCtrl.text) ?? 1,
        totalSemesters: int.tryParse(_totalSemestersCtrl.text) ?? 1,
        version: _versionCtrl.text.trim(),
        isActive: _status == 'ACTIVE',
        status: _status,
      );
    }

    if (mounted) {
      setState(() => _isSaving = false);
      if (ok) {
        showAcademicSnackBar(context,
            message: widget.curriculum == null ? 'Curriculum created' : 'Curriculum updated');
        context.pop(true);
      } else {
        final notifier = ref.read(collegeAcademicProvider.notifier);
        final errorMsg = notifier.lastError ?? 'Save failed';
        showAcademicSnackBar(context, message: errorMsg, isError: true);
      }
    }
  }

  Widget _buildLoadingCourses() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(color: AppColors.primary),
          SizedBox(height: 16),
          Text('Loading courses…',
              style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
        ],
      ),
    );
  }

  Widget _buildNoCourses() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.school_rounded, size: 64, color: AppColors.textMuted.withOpacity(0.4)),
          const SizedBox(height: 16),
          const Text('No courses found',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
          const SizedBox(height: 8),
          Text('Create a course first under Departments → Courses',
              style: TextStyle(fontSize: 13, color: AppColors.textMuted), textAlign: TextAlign.center),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: () => context.pop(),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Go Back'),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.curriculum != null;

    if (_error.isNotEmpty) {
      return AcademicErrorState(message: _error, onRetry: _loadData);
    }

    if (_isLoadingCourses) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: Text(isEdit ? 'Edit Curriculum' : 'Add Curriculum',
              style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.5)),
          centerTitle: false,
          elevation: 0,
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.textOnPrimary,
        ),
        body: SafeArea(child: _buildLoadingCourses()),
      );
    }

    final courses = _courses;

    if (courses.isEmpty) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: Text(isEdit ? 'Edit Curriculum' : 'Add Curriculum',
              style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.5)),
          centerTitle: false,
          elevation: 0,
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.textOnPrimary,
        ),
        body: SafeArea(child: _buildNoCourses()),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(isEdit ? 'Edit Curriculum' : 'Add Curriculum',
            style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.5)),
        centerTitle: false,
        elevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
      ),
      body: SafeArea(
        child: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            AcademicDropdown<Course>(
              label: 'Course',
              value: courses.firstWhereOrNull((c) => c.id == _selectedCourseId),
              items: courses,
              labelBuilder: (c) => '${c.name} (${c.code}) · ${c.categoryLabel}',
              onChanged: (v) => setState(() => _selectedCourseId = v?.id),
              icon: Icons.book_rounded,
              validator: (v) => v == null ? 'Select a course' : null,
            ),
            const SizedBox(height: 16),

            AcademicFormField(
              controller: _nameCtrl,
              label: 'Curriculum Name',
              hint: 'e.g. B.A Economics Curriculum',
              icon: Icons.school_rounded,
              validator: (v) => v == null || v.trim().isEmpty ? 'Name is required' : null,
            ),
            const SizedBox(height: 16),

            AcademicFormField(
              controller: _curriculumCodeCtrl,
              label: 'Curriculum Code',
              hint: 'e.g. BA-ECON-2026',
              icon: Icons.qr_code_rounded,
              validator: (v) => v == null || v.trim().isEmpty ? 'Code is required' : null,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9\-]')),
              ],
            ),
            const SizedBox(height: 16),

            AcademicFormField(
              controller: _regulationCtrl,
              label: 'Regulation',
              hint: 'e.g. 2026 Regulation',
              icon: Icons.description_rounded,
              validator: (v) => v == null || v.trim().isEmpty ? 'Regulation is required' : null,
            ),
            const SizedBox(height: 16),

            AcademicFormField(
              controller: _effectiveFromBatchCtrl,
              label: 'Effective From Batch',
              hint: 'e.g. 2026',
              icon: Icons.calendar_today_rounded,
              validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            ),
            const SizedBox(height: 16),

            AcademicFormField(
              controller: _effectiveToBatchCtrl,
              label: 'Effective To Batch',
              hint: 'e.g. 2030',
              icon: Icons.calendar_today_rounded,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            ),
            const SizedBox(height: 16),

            AcademicFormField(
              controller: _numberOfYearsCtrl,
              label: 'Number of Years',
              hint: 'e.g. 3',
              icon: Icons.today_rounded,
              validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            ),
            const SizedBox(height: 16),

            AcademicFormField(
              controller: _totalSemestersCtrl,
              label: 'Total Semesters',
              hint: 'e.g. 6',
              icon: Icons.today_rounded,
              validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            ),
            const SizedBox(height: 16),

            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Version',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                      letterSpacing: 0.4,
                    )),
                const SizedBox(height: 8),
                AcademicFormField(
                  controller: _versionCtrl,
                  label: 'Version',
                  hint: 'e.g. v1.0',
                  icon: Icons.tag_rounded,
                  validator: (v) => v == null || v.trim().isEmpty ? 'Version is required' : null,
                ),
              ],
            ),
            const SizedBox(height: 24),

            AcademicCard(
              bordered: false,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Status',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      )),
                  const SizedBox(height: 8),
                  DropdownButton<String>(
                    value: _status,
                    isExpanded: true,
                    underline: const SizedBox(),
                    items: ['ACTIVE', 'DRAFT', 'INACTIVE']
                        .map((s) => DropdownMenuItem<String>(
                              value: s,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                child: Text(s,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary,
                                    )),
                              ),
                            ))
                        .toList(),
                    onChanged: (v) => setState(() => _status = v!),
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
                    : Text(isEdit ? 'Update Curriculum' : 'Create Curriculum',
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
}

extension _IterableHelper<T> on Iterable<T> {
  T? firstWhereOrNull(bool Function(T) test) {
    for (final element in this) {
      if (test(element)) return element;
    }
    return null;
  }
}
