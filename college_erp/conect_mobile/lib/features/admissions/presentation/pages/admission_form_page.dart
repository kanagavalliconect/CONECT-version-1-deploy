import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../college_academic/data/college_academic_api.dart';
import '../../../college_academic/data/models/academic_models.dart';
import '../../data/admissions_repository.dart';
import '../../data/models/admission_model.dart';

class AdmissionFormPage extends ConsumerStatefulWidget {
  final String? collegeId;
  final AdmissionModel? initial;
  const AdmissionFormPage({super.key, this.collegeId, this.initial});

  @override
  ConsumerState<AdmissionFormPage> createState() => _AdmissionFormPageState();
}

class _AdmissionFormPageState extends ConsumerState<AdmissionFormPage> {
  String get _college =>
      widget.collegeId ?? ref.read(authProvider).user?.collegeId ?? '';
  bool get _isEdit => widget.initial != null;

  final _formKey = GlobalKey<FormState>();
  bool _loading = true;
  bool _saving = false;

  // controllers
  final _categoryCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _fatherCtrl = TextEditingController();
  final _fatherMobCtrl = TextEditingController();
  final _motherCtrl = TextEditingController();
  final _motherMobCtrl = TextEditingController();
  final _guardianCtrl = TextEditingController();
  final _mobileCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _stateCtrl = TextEditingController();
  final _districtCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  final _batchCtrl = TextEditingController();
  final _prevQualCtrl = TextEditingController();
  final _prevInstCtrl = TextEditingController();
  final _prevMarksCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  // dropdowns
  List<Department> _departments = [];
  List<Course> _courses = [];
  List<AcademicYearItem> _years = [];
  List<CourseOffering> _offerings = [];
  List<Semester> _semesters = [];
  String? _deptId;
  String? _courseId;
  String? _yearId;
  int? _studyYear;
  String? _semesterId;
  String _admissionType = 'NEW';
  String _gender = '';
  String _bloodGroup = '';

  DateTime _admissionDate = DateTime.now();
  DateTime? _dob;

  Uint8List? _photo;
  Uint8List? _tenth;
  Uint8List? _twelfth;
  Uint8List? _tc;

  @override
  void initState() {
    super.initState();
    _prefill();
    _load();
  }

  @override
  void dispose() {
    for (final c in [
      _categoryCtrl, _nameCtrl, _fatherCtrl, _fatherMobCtrl, _motherCtrl,
      _motherMobCtrl, _guardianCtrl, _mobileCtrl, _emailCtrl, _addressCtrl,
      _stateCtrl, _districtCtrl, _pinCtrl, _batchCtrl, _prevQualCtrl,
      _prevInstCtrl, _prevMarksCtrl, _notesCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _prefill() {
    final a = widget.initial;
    if (a == null) return;
    _categoryCtrl.text = a.admissionCategory ?? '';
    _nameCtrl.text = a.studentName;
    _fatherCtrl.text = a.fatherName ?? '';
    _fatherMobCtrl.text = a.fatherMobile ?? '';
    _motherCtrl.text = a.motherName ?? '';
    _motherMobCtrl.text = a.motherMobile ?? '';
    _guardianCtrl.text = a.guardianName ?? '';
    _mobileCtrl.text = a.studentMobile ?? '';
    _emailCtrl.text = a.studentEmail ?? '';
    _addressCtrl.text = a.permanentAddress ?? '';
    _stateCtrl.text = a.state ?? '';
    _districtCtrl.text = a.district ?? '';
    _pinCtrl.text = a.pincode ?? '';
    _batchCtrl.text = a.admissionBatch ?? '';
    _prevQualCtrl.text = a.previousQualification ?? '';
    _prevInstCtrl.text = a.previousInstitution ?? '';
    _prevMarksCtrl.text = a.previousMarks ?? '';
    _notesCtrl.text = a.notes ?? '';
    _admissionType = AdmissionStats.types.contains(a.admissionType) ? a.admissionType : 'NEW';
    _gender = a.gender ?? '';
    _bloodGroup = a.bloodGroup ?? '';
    _deptId = (a.departmentId != null && a.departmentId!.isNotEmpty) ? a.departmentId : null;
    _courseId = a.courseId.isNotEmpty ? a.courseId : null;
    _yearId = a.academicYearId.isNotEmpty ? a.academicYearId : null;
    _studyYear = a.yearOfStudy;
    _semesterId = (a.semesterId != null && a.semesterId!.isNotEmpty) ? a.semesterId : null;
    if (a.dateOfBirth != null) _dob = DateTime.tryParse(a.dateOfBirth!);
    if (a.admissionDate.isNotEmpty) {
      _admissionDate = DateTime.tryParse(a.admissionDate) ?? DateTime.now();
    }
  }

  Future<void> _load() async {
    final cid = _college;
    if (cid.isEmpty) {
      setState(() => _loading = false);
      return;
    }
    try {
      final api = CollegeAcademicApi.instance;
      final r = await Future.wait([
        api.listDepartments(cid),
        api.listCourses(cid),
        api.listAcademicYears(cid),
        api.listCourseOfferings(cid),
      ]);
      if (mounted) {
        setState(() {
          _departments = r[0] as List<Department>;
          _courses = r[1] as List<Course>;
          _years = r[2] as List<AcademicYearItem>;
          _offerings = r[3] as List<CourseOffering>;
          _loading = false;
        });
        if (_courseId != null && _yearId != null && _studyYear != null) {
          _loadSemesters();
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _snack('Error: $e');
      }
    }
  }

  CourseOffering? _findOffering() {
    if (_courseId == null || _yearId == null || _studyYear == null) return null;
    for (final o in _offerings) {
      if (o.courseId == _courseId &&
          o.academicYearId == _yearId &&
          o.yearOfStudy == _studyYear) {
        return o;
      }
    }
    return null;
  }

  Future<void> _loadSemesters() async {
    final offering = _findOffering();
    if (offering == null || _college.isEmpty) return;
    try {
      final list = await CollegeAcademicApi.instance
          .listSemesters(_college, courseOfferingId: offering.id);
      if (mounted) setState(() => _semesters = list);
    } catch (_) {}
  }

  Future<void> _pickFile(void Function(Uint8List) onPicked) async {
    final res = await FilePicker.pickFiles(withData: true);
    if (res == null || res.files.isEmpty) return;
    final b = res.files.single.bytes;
    if (b != null) onPicked(b);
  }

  Future<void> _pickDate({required bool isDob}) async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: (isDob ? _dob : _admissionDate) ?? now,
      firstDate: DateTime(1950),
      lastDate: now,
    );
    if (d == null) return;
    setState(() {
      if (isDob) {
        _dob = d;
      } else {
        _admissionDate = d;
      }
    });
  }

  String _d(DateTime? d) => d == null
      ? ''
      : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_courseId == null || _yearId == null) {
      _snack('Select course and academic year');
      return;
    }
    setState(() => _saving = true);
    final fields = <String, dynamic>{
      'admissionDate': _d(_admissionDate),
      'academicYearId': _yearId,
      'admissionType': _admissionType,
      'admissionCategory': _categoryCtrl.text.trim(),
      'studentName': _nameCtrl.text.trim(),
      'dateOfBirth': _d(_dob),
      'gender': _gender,
      'bloodGroup': _bloodGroup,
      'fatherName': _fatherCtrl.text.trim(),
      'fatherMobile': _fatherMobCtrl.text.trim(),
      'motherName': _motherCtrl.text.trim(),
      'motherMobile': _motherMobCtrl.text.trim(),
      'guardianName': _guardianCtrl.text.trim(),
      'studentMobile': _mobileCtrl.text.trim(),
      'studentEmail': _emailCtrl.text.trim(),
      'permanentAddress': _addressCtrl.text.trim(),
      'state': _stateCtrl.text.trim(),
      'district': _districtCtrl.text.trim(),
      'pincode': _pinCtrl.text.trim(),
      'departmentId': _deptId ?? '',
      'courseId': _courseId,
      'admissionBatch': _batchCtrl.text.trim(),
      'yearOfStudy': _studyYear,
      'semesterId': _semesterId ?? '',
      'previousQualification': _prevQualCtrl.text.trim(),
      'previousInstitution': _prevInstCtrl.text.trim(),
      'previousMarks': _prevMarksCtrl.text.trim(),
      'notes': _notesCtrl.text.trim(),
    };
    try {
      final repo = admissionsRepositoryProvider;
      final override = _college.isEmpty ? null : _college;
      if (_isEdit) {
        await repo.update(widget.initial!.id, fields,
            studentPhoto: _photo,
            tenthMarksheet: _tenth,
            twelfthMarksheet: _twelfth,
            transferCertificate: _tc,
            overrideCollegeId: override);
      } else {
        await repo.create(fields,
            studentPhoto: _photo,
            tenthMarksheet: _tenth,
            twelfthMarksheet: _twelfth,
            transferCertificate: _tc,
            overrideCollegeId: override);
      }
      if (mounted) {
        _snack(_isEdit ? 'Admission updated' : 'Application submitted');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) _snack('Error: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: Text(_isEdit ? 'Edit Admission' : 'New Admission',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
            : Form(
                key: _formKey,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    16, 14, 16, 14 + MediaQuery.of(context).padding.bottom,
                  ),
                children: [
                  _section('Admission Details'),
                  Row(
                    children: [
                      Expanded(child: _dateField('Admission Date', _admissionDate, () => _pickDate(isDob: false))),
                      const SizedBox(width: 12),
                      Expanded(child: _dropdown('Academic Year', _yearId,
                          _years.map((y) => MapEntry(y.id, y.name)).toList(), (v) {
                        setState(() {
                          _yearId = v;
                          _semesterId = null;
                        });
                      })),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                          child: _dropdown('Admission Type', _admissionType,
                              AdmissionStats.types.map((t) => MapEntry(t, t.replaceAll('_', ' '))).toList(),
                              (v) => setState(() => _admissionType = v ?? 'NEW'))),
                      const SizedBox(width: 12),
                      Expanded(child: _field('Category', _categoryCtrl)),
                    ],
                  ),

                  _section('Student Details'),
                  _field('Full Name', _nameCtrl, required: true),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _dateField('Date of Birth', _dob, () => _pickDate(isDob: true))),
                      const SizedBox(width: 12),
                      Expanded(
                          child: _dropdown('Gender', _gender.isEmpty ? null : _gender,
                              const [MapEntry('Male', 'Male'), MapEntry('Female', 'Female'), MapEntry('Other', 'Other')],
                              (v) => setState(() => _gender = v ?? ''))),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _dropdown('Blood Group', _bloodGroup.isEmpty ? null : _bloodGroup,
                      const [MapEntry('', 'Select'), MapEntry('A+', 'A+'), MapEntry('A-', 'A-'), MapEntry('B+', 'B+'), MapEntry('B-', 'B-'), MapEntry('O+', 'O+'), MapEntry('O-', 'O-'), MapEntry('AB+', 'AB+'), MapEntry('AB-', 'AB-')],
                      (v) => setState(() => _bloodGroup = v ?? '')),
                  const SizedBox(height: 12),
                  _fileField('Student Photograph', _photo, (b) => setState(() => _photo = b)),

                  _section('Parent Details'),
                  Row(
                    children: [
                      Expanded(child: _field("Father's Name", _fatherCtrl)),
                      const SizedBox(width: 12),
                      Expanded(child: _field("Father's Mobile", _fatherMobCtrl)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _field("Mother's Name", _motherCtrl)),
                      const SizedBox(width: 12),
                      Expanded(child: _field("Mother's Mobile", _motherMobCtrl)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _field('Guardian Name (optional)', _guardianCtrl),

                  _section('Contact Details'),
                  Row(
                    children: [
                      Expanded(child: _field('Student Mobile', _mobileCtrl)),
                      const SizedBox(width: 12),
                      Expanded(child: _field('Student Email', _emailCtrl)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _field('Permanent Address', _addressCtrl),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _field('State', _stateCtrl)),
                      const SizedBox(width: 12),
                      Expanded(child: _field('District', _districtCtrl)),
                      const SizedBox(width: 12),
                      Expanded(child: _field('Pincode', _pinCtrl)),
                    ],
                  ),

                  _section('Academic Details'),
                  Row(
                    children: [
                      Expanded(
                          child: _dropdown('Department', _deptId,
                              _departments.map((d) => MapEntry(d.id, d.name)).toList(),
                              (v) => setState(() => _deptId = v))),
                      const SizedBox(width: 12),
                      Expanded(
                          child: _dropdown('Course / Programme', _courseId,
                              _courses.map((c) => MapEntry(c.id, c.name)).toList(), (v) {
                        setState(() {
                          _courseId = v;
                          _studyYear = null;
                          _semesterId = null;
                          _semesters = [];
                        });
                      })),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _field('Admission Batch', _batchCtrl)),
                      const SizedBox(width: 12),
                      Expanded(
                          child: _dropdown('Year of Study', _studyYear?.toString(),
                              _studyYearItems(), (v) {
                        setState(() {
                          _studyYear = int.parse(v!);
                          _semesterId = null;
                        });
                        _loadSemesters();
                      })),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _dropdown('Semester', _semesterId,
                      _semesters.map((s) => MapEntry(s.id, s.semesterLabel)).toList(),
                      (v) => setState(() => _semesterId = v)),
                  const SizedBox(height: 12),
                  _field('Previous Qualification', _prevQualCtrl),
                  const SizedBox(height: 12),
                  _field('Previous Institution', _prevInstCtrl),
                  const SizedBox(height: 12),
                  _field('Previous Marks / Percentage', _prevMarksCtrl),

                  _section('Documents'),
                  _fileField('10th Marksheet', _tenth, (b) => setState(() => _tenth = b)),
                  const SizedBox(height: 12),
                  _fileField('12th Marksheet', _twelfth, (b) => setState(() => _twelfth = b)),
                  const SizedBox(height: 12),
                  _fileField('Transfer Certificate', _tc, (b) => setState(() => _tc = b)),

                  _section('Notes'),
                  _field('Notes', _notesCtrl),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton(
                      onPressed: _saving ? null : _submit,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.textOnPrimary,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: _saving
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Text(_isEdit ? 'Save Changes' : 'Submit Application',
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    ),
                  ),
                ],
              ),
            ),
        ),
    );
  }

  List<MapEntry<String, String>> _studyYearItems() {
    Course? course;
    for (final c in _courses) {
      if (c.id == _courseId) {
        course = c;
        break;
      }
    }
    final years = course?.durationYears ?? 4;
    return List.generate(years, (i) => MapEntry('${i + 1}', 'Year ${i + 1}'));
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 10),
        child: Text(title.toUpperCase(),
            style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppColors.textMuted,
                letterSpacing: 0.6)),
      );

  Widget _field(String label, TextEditingController c, {bool required = false}) {
    return TextFormField(
      controller: c,
      validator: required
          ? (v) => (v == null || v.trim().isEmpty) ? 'Required' : null
          : null,
      decoration: _dec(label),
      style: const TextStyle(fontSize: 14),
    );
  }

  Widget _dateField(String label, DateTime? value, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: InputDecorator(
        decoration: _dec(label),
        child: Text(_d(value).isEmpty ? 'Select date' : _d(value),
            style: TextStyle(
                fontSize: 14,
                color: _d(value).isEmpty ? AppColors.textMuted : AppColors.textPrimary)),
      ),
    );
  }

  Widget _dropdown(String label, String? value, List<MapEntry<String, String>> items,
      ValueChanged<String?> onChanged) {
    return DropdownButtonFormField<String>(
      value: value,
      isExpanded: true,
      decoration: _dec(label),
      items: items
          .map((e) => DropdownMenuItem(
              value: e.key.isEmpty ? null : e.key,
              child: Text(e.value,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600))))
          .toList(),
      onChanged: items.isEmpty ? null : onChanged,
    );
  }

  Widget _fileField(String label, Uint8List? bytes, ValueChanged<Uint8List> onPicked) {
    return InkWell(
      onTap: () => _pickFile(onPicked),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Icon(bytes == null ? Icons.upload_file_rounded : Icons.check_circle,
                color: bytes == null ? AppColors.primary : AppColors.success, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(bytes == null ? 'Tap to upload $label' : '$label selected',
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: bytes == null ? FontWeight.w500 : FontWeight.w700,
                      color: bytes == null ? AppColors.textMuted : AppColors.textPrimary)),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _dec(String label) => InputDecoration(
        labelText: label,
        filled: true,
        fillColor: AppColors.surface,
        isDense: true,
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