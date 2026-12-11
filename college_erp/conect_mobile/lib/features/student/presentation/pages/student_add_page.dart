import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/app_drawer.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../college_academic/data/models/academic_models.dart';
import '../../../college_academic/presentation/providers/college_academic_provider.dart';
import '../../data/models/student_model.dart';
import '../../data/repositories/student_repository.dart';
import '../providers/student_provider.dart';

class StudentAddPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const StudentAddPage({super.key, this.collegeId});

  @override
  ConsumerState<StudentAddPage> createState() => _StudentAddPageState();
}

class _StudentAddPageState extends ConsumerState<StudentAddPage> {
  final _formKey = GlobalKey<FormState>();
  final _studentIdCtrl = TextEditingController();
  final _admissionNoCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _rollNumberCtrl = TextEditingController();
  final _genderCtrl = TextEditingController();
  final _bloodGroupCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _parentNameCtrl = TextEditingController();
  final _parentPhoneCtrl = TextEditingController();
  final _parentEmailCtrl = TextEditingController();
  final _parentOccupationCtrl = TextEditingController();
  final _emergencyContactCtrl = TextEditingController();
  final _photoUrlCtrl = TextEditingController();
  final _aadharNumberCtrl = TextEditingController();
  final _previousSchoolCtrl = TextEditingController();
  final _percentageCtrl = TextEditingController();
  final _dobCtrl = TextEditingController();
  final _admissionDateCtrl = TextEditingController();

  String _selectedStatus = 'ACTIVE';
  bool _createUserAccount = false;
  final _passwordCtrl = TextEditingController();
  bool _loading = false;

  // Linked academic catalog (cascade: dept → course → year → study year → semester)
  Department? _selectedDept;
  Course? _selectedCourse;
  AcademicYearItem? _selectedYear;
  int? _studyYear;
  Semester? _selectedSemester;
  List<Department> _departments = [];
  List<Course> _courses = [];
  List<AcademicYearItem> _years = [];
  List<CourseOffering> _offerings = [];
  List<Semester> _semesters = [];
  DateTime? _dob;
  DateTime? _admissionDate;

  String? get _collegeId {
    final cid = widget.collegeId;
    if (cid != null && cid.isNotEmpty) return cid;
    return ref.read(authProvider).user?.collegeId;
  }

  @override
  void initState() {
    super.initState();
    _loadAcademic();
  }

  Future<void> _loadAcademic() async {
    final cid = _collegeId;
    if (cid == null || cid.isEmpty) return;
    final academic = ref.read(collegeAcademicProvider.notifier);
    await academic.loadDepartments(cid);
    await academic.loadAcademicYears(cid);
    await academic.loadOfferings(cid);
    if (mounted) {
      setState(() {
        _departments = List<Department>.from(academic.departments);
        _years = List<AcademicYearItem>.from(academic.years);
        _offerings = List<CourseOffering>.from(academic.offerings);
      });
    }
  }

  CourseOffering? _matchingOffering() {
    if (_selectedCourse == null || _selectedYear == null || _studyYear == null) return null;
    for (final o in _offerings) {
      if (o.courseId == _selectedCourse!.id &&
          o.academicYearId == _selectedYear!.id &&
          o.yearOfStudy == _studyYear) {
        return o;
      }
    }
    return null;
  }

  Future<void> _reloadSemesters() async {
    final cid = _collegeId;
    final offering = _matchingOffering();
    if (cid == null || cid.isEmpty || offering == null) {
      if (mounted) {
        setState(() {
          _semesters = [];
          _selectedSemester = null;
        });
      }
      return;
    }
    final academic = ref.read(collegeAcademicProvider.notifier);
    await academic.loadSemesters(cid, courseOfferingId: offering.id);
    if (mounted) {
      setState(() {
        _semesters = List<Semester>.from(academic.semesters);
        _selectedSemester = _semesters.isNotEmpty ? _semesters.first : null;
      });
    }
  }

  @override
  void dispose() {
    _studentIdCtrl.dispose();
    _admissionNoCtrl.dispose();
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _rollNumberCtrl.dispose();
    _genderCtrl.dispose();
    _bloodGroupCtrl.dispose();
    _addressCtrl.dispose();
    _parentNameCtrl.dispose();
    _parentPhoneCtrl.dispose();
    _parentEmailCtrl.dispose();
    _parentOccupationCtrl.dispose();
    _emergencyContactCtrl.dispose();
    _photoUrlCtrl.dispose();
    _aadharNumberCtrl.dispose();
    _previousSchoolCtrl.dispose();
    _percentageCtrl.dispose();
    _dobCtrl.dispose();
    _admissionDateCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final repo = ref.read(studentRepositoryProvider);
      final created = await repo.createStudent({
        'studentId': _studentIdCtrl.text.trim(),
        'admissionNo': _admissionNoCtrl.text.trim(),
        'name': _nameCtrl.text.trim(),
        'email': _emailCtrl.text.trim().isEmpty ? null : _emailCtrl.text.trim(),
        'phone': _phoneCtrl.text.trim().isEmpty ? null : _phoneCtrl.text.trim(),
        'dateOfBirth': _dob?.toIso8601String(),
        'gender': _genderCtrl.text.trim().isEmpty ? null : _genderCtrl.text.trim(),
        'bloodGroup': _bloodGroupCtrl.text.trim().isEmpty ? null : _bloodGroupCtrl.text.trim(),
        'department': _selectedDept?.name,
        'departmentId': _selectedDept?.id,
        'course': _selectedCourse?.name,
        'courseId': _selectedCourse?.id,
        'semester': _selectedSemester?.semesterNumber ?? 1,
        'rollNumber': _rollNumberCtrl.text.trim().isEmpty ? null : _rollNumberCtrl.text.trim(),
        'admissionDate': _admissionDate?.toIso8601String(),
        'status': _selectedStatus,
        'address': _addressCtrl.text.trim().isEmpty ? null : _addressCtrl.text.trim(),
        'parentName': _parentNameCtrl.text.trim().isEmpty ? null : _parentNameCtrl.text.trim(),
        'parentPhone': _parentPhoneCtrl.text.trim().isEmpty ? null : _parentPhoneCtrl.text.trim(),
        'parentEmail': _parentEmailCtrl.text.trim().isEmpty ? null : _parentEmailCtrl.text.trim(),
        'parentOccupation': _parentOccupationCtrl.text.trim().isEmpty ? null : _parentOccupationCtrl.text.trim(),
        'emergencyContact': _emergencyContactCtrl.text.trim().isEmpty ? null : _emergencyContactCtrl.text.trim(),
        'photoUrl': _photoUrlCtrl.text.trim().isEmpty ? null : _photoUrlCtrl.text.trim(),
        'aadharNumber': _aadharNumberCtrl.text.trim().isEmpty ? null : _aadharNumberCtrl.text.trim(),
        'previousSchool': _previousSchoolCtrl.text.trim().isEmpty ? null : _previousSchoolCtrl.text.trim(),
        'percentage': _percentageCtrl.text.trim().isEmpty ? null : int.tryParse(_percentageCtrl.text),
        'createUserAccount': _createUserAccount,
        if (_createUserAccount) 'userPassword': _passwordCtrl.text.trim(),
      }, overrideCollegeId: widget.collegeId);

      // Enroll the new student into the selected offering + semester
      // (captures academicYear + study year + course/semester FKs).
      final offering = _matchingOffering();
      if (offering != null && _selectedSemester != null) {
        try {
          await repo.enrollStudent(
            created.id,
            academicYear: offering.academicYearName.isNotEmpty
                ? offering.academicYearName
                : (_selectedYear?.name ?? ''),
            courseId: offering.courseId,
            semesterId: _selectedSemester!.id,
            overrideCollegeId: widget.collegeId,
          );
        } catch (_) {
          // Non-fatal: the student was created; enrollment can be retried from the detail page.
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Student created successfully'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: AppColors.danger,
          ),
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
        title: const Text(
          'Add Student',
          style: TextStyle(color: AppColors.textWhite, fontWeight: FontWeight.w800),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        iconTheme: const IconThemeData(color: AppColors.textWhite),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Student Information',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _textField('Student ID', _studentIdCtrl, 'Enter student ID', validator: (v) => v!.isEmpty ? 'Required' : null),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _textField('Admission No', _admissionNoCtrl, 'Enter admission no', validator: (v) => v!.isEmpty ? 'Required' : null),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _textField('Full Name', _nameCtrl, 'Enter full name', validator: (v) => v!.isEmpty ? 'Required' : null),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _textField('Email', _emailCtrl, 'Enter email',
                          keyboardType: TextInputType.emailAddress, validator: _emailValidator),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _textField('Phone', _phoneCtrl, 'Enter phone',
                          keyboardType: TextInputType.phone),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(child: _dateField('Date of Birth', _dobCtrl, _pickDob)),
                    const SizedBox(width: 12),
                    Expanded(
                        child: _dateField('Admission Date', _admissionDateCtrl, _pickAdmissionDate)),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _textField('Gender', _genderCtrl, 'e.g. Male/Female'),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _textField('Blood Group', _bloodGroupCtrl, 'e.g. O+'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _deptDropdown(),
                const SizedBox(height: 16),
                _courseDropdown(),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _yearDropdown()),
                    const SizedBox(width: 12),
                    Expanded(child: _studyYearDropdown()),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _semesterDropdown()),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _textField('Roll Number', _rollNumberCtrl, 'Enter roll number'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _statusDropdown(),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _textField('Percentage', _percentageCtrl, 'e.g. 85', keyboardType: TextInputType.number),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                Text(
                  'Parent / Guardian Information',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 16),
                _textField('Parent Name', _parentNameCtrl, 'Enter parent name'),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _textField('Parent Phone', _parentPhoneCtrl, 'Enter phone'),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _textField('Parent Email', _parentEmailCtrl, 'Enter email'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _textField('Parent Occupation', _parentOccupationCtrl, 'Enter occupation'),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _textField('Emergency Contact', _emergencyContactCtrl, 'Enter emergency contact'),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                Text(
                  'Additional Information',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 16),
                _textField('Address', _addressCtrl, 'Enter address'),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _textField('Photo URL', _photoUrlCtrl, 'Enter photo URL'),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _textField('Aadhar Number', _aadharNumberCtrl, 'Enter Aadhar'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _textField('Previous School', _previousSchoolCtrl, 'Enter previous school'),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // ─── USER ACCOUNT TOGGLE ───
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.primary.withOpacity(0.3), width: 1),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Checkbox(
                            value: _createUserAccount,
                            onChanged: (v) => setState(() => _createUserAccount = v ?? false),
                            activeColor: AppColors.primary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Create User Account for Student',
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                      if (_createUserAccount) ...[
                        const SizedBox(height: 12),
                        _textField('Password', _passwordCtrl, 'Set password (min 6)',
                            obscureText: true,
                            validator: (v) =>
                                (v == null || v.trim().length < 6) ? 'Min 6 characters' : null),
                        const SizedBox(height: 8),
                        const Text(
                          'The student will sign in with the email above and this password.',
                          style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _loading ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.textWhite,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 4,
                    ),
                    child: _loading
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Create Student', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _statusDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Status',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w800,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: AppColors.surfaceAlt,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true,
              value: _selectedStatus,
              items: const [
                'ACTIVE',
                'ON_LEAVE',
                'SUSPENDED',
                'GRADUATED',
                'DROPPED_OUT',
                'TERMINATED',
              ].map((status) {
                return DropdownMenuItem<String>(
                  value: status,
                  child: Text(
                    status.replaceAll('_', ' ').toTitleCase(),
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                );
              }).toList(),
              onChanged: (val) {
                if (val != null) {
                  setState(() => _selectedStatus = val);
                }
              },
            ),
          ),
        ),
      ],
    );
  }

  // ── Department / Course dropdowns (linked to academic catalog) ──
  Widget _deptDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Department',
            style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w800, fontSize: 14)),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: AppColors.surfaceAlt,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<Department>(
              isExpanded: true,
              value: _selectedDept,
              hint: const Text('Select department',
                  style: TextStyle(fontSize: 14, color: AppColors.textMuted)),
              items: _departments
                  .map((d) => DropdownMenuItem(
                        value: d,
                        child: Text(d.name,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                      ))
                  .toList(),
              onChanged: (v) async {
                setState(() {
                  _selectedDept = v;
                  _selectedCourse = null;
                  _courses = [];
                });
                final cid = _collegeId;
                if (v != null && cid != null && cid.isNotEmpty) {
                  final academic = ref.read(collegeAcademicProvider.notifier);
                  await academic.loadCourses(cid, departmentId: v.id);
                  if (mounted) {
                    setState(() => _courses = List<Course>.from(academic.courses));
                  }
                }
              },
            ),
          ),
        ),
        if (_departments.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('No departments yet — create them under Academic → Departments.',
                style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
          ),
      ],
    );
  }

  Widget _courseDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Course',
            style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w800, fontSize: 14)),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: AppColors.surfaceAlt,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<Course>(
              isExpanded: true,
              value: _selectedCourse,
              hint: Text(_selectedDept == null ? 'Select a department first' : 'Select course',
                  style: const TextStyle(fontSize: 14, color: AppColors.textMuted)),
              items: _courses
                  .map((c) => DropdownMenuItem(
                        value: c,
                        child: Text('${c.name} (${c.code})',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                      ))
                  .toList(),
              onChanged: _selectedDept == null
                  ? null
                  : (v) {
                      setState(() {
                        _selectedCourse = v;
                        _selectedSemester = null;
                        _semesters = [];
                      });
                      _reloadSemesters();
                    },
            ),
          ),
        ),
      ],
    );
  }

  // ── Cascading dropdowns: Academic Year / Study Year / Semester ──
  Widget _labeledDropdown<T>({
    required String label,
    required T? value,
    required String hint,
    required List<T> items,
    required String Function(T) labelOf,
    required ValueChanged<T?> onChanged,
    bool enabled = true,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(
                color: AppColors.textPrimary, fontWeight: FontWeight.w800, fontSize: 14)),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: AppColors.surfaceAlt,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              isExpanded: true,
              value: value,
              hint: Text(hint, style: const TextStyle(fontSize: 14, color: AppColors.textMuted)),
              items: items
                  .map((it) => DropdownMenuItem(
                        value: it,
                        child: Text(labelOf(it),
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                      ))
                  .toList(),
              onChanged: enabled ? onChanged : null,
            ),
          ),
        ),
      ],
    );
  }

  Widget _yearDropdown() => _labeledDropdown<AcademicYearItem>(
        label: 'Academic Year',
        value: _selectedYear,
        hint: 'Select year',
        items: _years,
        labelOf: (y) => y.name,
        onChanged: (v) {
          setState(() {
            _selectedYear = v;
            _selectedSemester = null;
            _semesters = [];
          });
          _reloadSemesters();
        },
      );

  String _studyYearLabel(int n) {
    switch (n) {
      case 1:
        return 'First Year';
      case 2:
        return 'Second Year';
      case 3:
        return 'Third Year';
      case 4:
        return 'Fourth Year';
      default:
        return 'Year $n';
    }
  }

  Widget _studyYearDropdown() => _labeledDropdown<int>(
        label: 'Study Year',
        value: _studyYear,
        hint: 'Select',
        items: const [1, 2, 3, 4],
        labelOf: _studyYearLabel,
        onChanged: (v) {
          setState(() {
            _studyYear = v;
            _selectedSemester = null;
            _semesters = [];
          });
          _reloadSemesters();
        },
      );

  Widget _semesterDropdown() {
    final offering = _matchingOffering();
    final String hint;
    if (_selectedCourse == null) {
      hint = 'Select course first';
    } else if (_selectedYear == null || _studyYear == null) {
      hint = 'Select year & study year';
    } else if (offering == null) {
      hint = 'No offering for this selection';
    } else {
      hint = 'Select semester';
    }
    return _labeledDropdown<Semester>(
      label: 'Semester',
      value: _selectedSemester,
      hint: hint,
      items: _semesters,
      labelOf: (s) => s.name,
      enabled: _semesters.isNotEmpty,
      onChanged: (v) => setState(() => _selectedSemester = v),
    );
  }

  // ── Date picker field ──
  Widget _dateField(String label, TextEditingController ctrl, VoidCallback onPick) {
    return TextFormField(
      controller: ctrl,
      readOnly: true,
      decoration: InputDecoration(
        labelText: label,
        hintText: 'Select date',
        hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 12),
        labelStyle: const TextStyle(color: AppColors.textMuted, fontSize: 12, fontWeight: FontWeight.w600),
        suffixIcon: IconButton(
          icon: const Icon(Icons.calendar_today_rounded, size: 18, color: AppColors.textMuted),
          onPressed: onPick,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primary, width: 2),
        ),
        filled: true,
        fillColor: AppColors.surfaceAlt,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
    );
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dob ?? DateTime(now.year - 18, now.month, now.day),
      firstDate: DateTime(1950),
      lastDate: now,
    );
    if (picked != null && mounted) {
      setState(() {
        _dob = picked;
        _dobCtrl.text = _fmtDate(picked);
      });
    }
  }

  Future<void> _pickAdmissionDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _admissionDate ?? now,
      firstDate: DateTime(1950),
      lastDate: now,
    );
    if (picked != null && mounted) {
      setState(() {
        _admissionDate = picked;
        _admissionDateCtrl.text = _fmtDate(picked);
      });
    }
  }

  String _fmtDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  String? _emailValidator(String? v) {
    final e = v?.trim() ?? '';
    if (e.isEmpty) {
      return _createUserAccount ? 'Email required for login' : null;
    }
    if (!RegExp(r'^[\w.\-]+@[\w\-]+\.[\w.\-]+$').hasMatch(e)) return 'Enter a valid email';
    return null;
  }

  Widget _textField(String label, TextEditingController ctrl, String hint,
      {String? Function(String?)? validator, bool obscureText = false, bool readOnly = false, TextInputType? keyboardType}) {
    return TextFormField(
      controller: ctrl,
      validator: validator,
      obscureText: obscureText,
      readOnly: readOnly,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        hintStyle: TextStyle(color: AppColors.textMuted, fontSize: 12),
        labelStyle: TextStyle(color: AppColors.textMuted, fontSize: 12, fontWeight: FontWeight.w600),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.primary, width: 2),
        ),
        filled: true,
        fillColor: AppColors.surfaceAlt,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
    );
  }
}

extension _TitleCase on String {
  String toTitleCase() {
    return split(' ').map((w) => w.isNotEmpty ? w[0].toUpperCase() + w.substring(1).toLowerCase() : w).join(' ');
  }
}
