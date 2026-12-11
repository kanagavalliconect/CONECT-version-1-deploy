import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/app_drawer.dart';
import '../providers/student_provider.dart';

/// StudentStatus enum values matching the Prisma schema
const List<String> _studentStatuses = [
  'ACTIVE',
  'ON_LEAVE',
  'SUSPENDED',
  'GRADUATED',
  'DROPPED_OUT',
  'TERMINATED',
];

class StudentEditPage extends ConsumerStatefulWidget {
  final String id;
  final String? collegeId;
  const StudentEditPage({super.key, required this.id, this.collegeId});

  @override
  ConsumerState<StudentEditPage> createState() => _StudentEditPageState();
}

class _StudentEditPageState extends ConsumerState<StudentEditPage> {
  final _formKey = GlobalKey<FormState>();
  final _studentIdCtrl = TextEditingController();
  final _admissionNoCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _departmentCtrl = TextEditingController();
  final _courseCtrl = TextEditingController();
  final _semesterCtrl = TextEditingController();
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

  String _selectedStatus = 'ACTIVE';
  bool _loading = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadStudent();
  }

  Future<void> _loadStudent() async {
    final repo = ref.read(studentRepositoryProvider);
    try {
      final student = await repo.getStudent(widget.id);
      if (!mounted) return;
      _studentIdCtrl.text = student.studentId;
      _admissionNoCtrl.text = student.admissionNo;
      _nameCtrl.text = student.name;
      _emailCtrl.text = student.email ?? '';
      _phoneCtrl.text = student.phone ?? '';
      _departmentCtrl.text = student.department ?? '';
      _courseCtrl.text = student.course ?? '';
      _semesterCtrl.text = student.semester?.toString() ?? '';
      _rollNumberCtrl.text = student.rollNumber ?? '';
      _genderCtrl.text = student.gender ?? '';
      _bloodGroupCtrl.text = student.bloodGroup ?? '';
      _addressCtrl.text = student.address ?? '';
      _parentNameCtrl.text = student.parentName ?? '';
      _parentPhoneCtrl.text = student.parentPhone ?? '';
      _parentEmailCtrl.text = student.parentEmail ?? '';
      _parentOccupationCtrl.text = student.parentOccupation ?? '';
      _emergencyContactCtrl.text = student.emergencyContact ?? '';
      _photoUrlCtrl.text = student.photoUrl ?? '';
      _aadharNumberCtrl.text = student.aadharNumber ?? '';
      _previousSchoolCtrl.text = student.previousSchool ?? '';
      _percentageCtrl.text = student.percentage?.toString() ?? '';
      _selectedStatus = student.status;
      setState(() {});
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load student: $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final repo = ref.read(studentRepositoryProvider);
      await repo.updateStudent(
        widget.id,
        {
          'studentId': _studentIdCtrl.text.trim(),
          'admissionNo': _admissionNoCtrl.text.trim(),
          'name': _nameCtrl.text.trim(),
          'email': _emailCtrl.text.trim().isEmpty ? null : _emailCtrl.text.trim(),
          'phone': _phoneCtrl.text.trim().isEmpty ? null : _phoneCtrl.text.trim(),
          'gender': _genderCtrl.text.trim().isEmpty ? null : _genderCtrl.text.trim(),
          'bloodGroup': _bloodGroupCtrl.text.trim().isEmpty ? null : _bloodGroupCtrl.text.trim(),
          'department': _departmentCtrl.text.trim().isEmpty ? null : _departmentCtrl.text.trim(),
          'course': _courseCtrl.text.trim().isEmpty ? null : _courseCtrl.text.trim(),
          'semester': _semesterCtrl.text.trim().isEmpty
              ? null
              : int.tryParse(_semesterCtrl.text),
          'rollNumber': _rollNumberCtrl.text.trim().isEmpty ? null : _rollNumberCtrl.text.trim(),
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
        },
        overrideCollegeId: widget.collegeId,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Student updated successfully'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, true); // signal refresh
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
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _studentIdCtrl.dispose();
    _admissionNoCtrl.dispose();
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _departmentCtrl.dispose();
    _courseCtrl.dispose();
    _semesterCtrl.dispose();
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
    super.dispose();
  }

  Widget _textField(String label, TextEditingController ctrl, String hint,
      {String? Function(String?)? validator, bool readOnly = false, TextInputType? keyboardType}) {
    return TextFormField(
      controller: ctrl,
      validator: validator,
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
              items: _studentStatuses.map((status) {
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Edit Student',
          style: TextStyle(color: AppColors.textWhite, fontWeight: FontWeight.w800, fontSize: 18),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        iconTheme: const IconThemeData(color: AppColors.textWhite),
      ),
      drawer: const AppDrawer(),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : Form(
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
                            child: _textField('Student ID', _studentIdCtrl, 'Enter student ID',
                                validator: (v) => v!.isEmpty ? 'Required' : null),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _textField('Admission No', _admissionNoCtrl, 'Enter admission no',
                                validator: (v) => v!.isEmpty ? 'Required' : null),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _textField('Full Name', _nameCtrl, 'Enter full name',
                          validator: (v) => v!.isEmpty ? 'Required' : null),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _textField('Email', _emailCtrl, 'Enter email'),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _textField('Phone', _phoneCtrl, 'Enter phone'),
                          ),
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
                      Row(
                        children: [
                          Expanded(
                            child: _textField('Department', _departmentCtrl, 'Enter department'),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _textField('Course', _courseCtrl, 'Enter course'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _textField('Semester', _semesterCtrl, '1',
                                keyboardType: TextInputType.number),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _textField('Roll Number', _rollNumberCtrl, 'Enter roll number'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(child: _statusDropdown()),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _textField('Percentage', _percentageCtrl, 'e.g. 85',
                                keyboardType: TextInputType.number),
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
                      const SizedBox(height: 32),

                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton(
                          onPressed: _saving ? null : _submit,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: AppColors.textWhite,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            elevation: 4,
                          ),
                          child: _saving
                              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Text('Save Changes', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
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
}

extension _TitleCase on String {
  String toTitleCase() {
    return split(' ').map((w) => w.isNotEmpty ? w[0].toUpperCase() + w.substring(1).toLowerCase() : w).join(' ');
  }
}
