import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../college_academic/data/models/academic_models.dart';
import '../../../college_academic/presentation/providers/college_academic_provider.dart';
import '../../data/models/staff_model.dart';
import '../providers/staff_provider.dart';

const List<String> _staffRoles = [
  'PRINCIPAL',
  'VICE_PRINCIPAL',
  'DEAN',
  'HOD',
  'PROFESSOR',
  'ASSOCIATE_PROFESSOR',
  'ASSISTANT_PROFESSOR',
  'LECTURER',
  'LAB_ASSISTANT',
  'LIBRARIAN',
  'OFFICE_STAFF',
  'ACCOUNTANT',
  'SECURITY',
  'DRIVER',
  'OTHER',
];

const List<String> _staffStatuses = [
  'ACTIVE',
  'ON_LEAVE',
  'SUSPENDED',
  'RESIGNED',
  'TERMINATED',
];

const List<String> _employmentTypes = [
  'PERMANENT',
  'CONTRACTUAL',
  'PART_TIME',
  'GUEST_VISITING',
];

class StaffEditPage extends ConsumerStatefulWidget {
  final String id;
  final String? collegeId;
  const StaffEditPage({super.key, required this.id, this.collegeId});

  @override
  ConsumerState<StaffEditPage> createState() => _StaffEditPageState();
}

class _StaffEditPageState extends ConsumerState<StaffEditPage> {
  String get _college =>
      widget.collegeId ?? ref.read(authProvider).user?.collegeId ?? '';

  bool _loading = true;
  bool _saving = false;
  StaffModel? _staff;

  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _designationCtrl = TextEditingController();
  final _dobCtrl = TextEditingController();
  final _salaryCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _qualCtrl = TextEditingController();
  final _expCtrl = TextEditingController();
  final _emergencyCtrl = TextEditingController();

  String _role = 'LECTURER';
  String _status = 'ACTIVE';
  String _employment = 'PERMANENT';
  String? _deptId;
  List<Department> _departments = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [
      _nameCtrl,
      _emailCtrl,
      _phoneCtrl,
      _designationCtrl,
      _dobCtrl,
      _salaryCtrl,
      _addressCtrl,
      _qualCtrl,
      _expCtrl,
      _emergencyCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final s = await ref.read(staffRepositoryProvider).getStaff(
            widget.id,
            overrideCollegeId: widget.collegeId,
          );
      _staff = s;
      _nameCtrl.text = s.name;
      _emailCtrl.text = s.email ?? '';
      _phoneCtrl.text = s.phone ?? '';
      _designationCtrl.text = s.designation ?? '';
      _dobCtrl.text = s.dateOfJoining ?? '';
      _salaryCtrl.text = s.salary?.toString() ?? '';
      _addressCtrl.text = s.address ?? '';
      _qualCtrl.text = s.qualifications ?? '';
      _expCtrl.text = s.experienceYears?.toString() ?? '';
      _emergencyCtrl.text = s.emergencyContact ?? '';
      _role = _staffRoles.contains(s.role) ? s.role : 'LECTURER';
      _status = _staffStatuses.contains(s.status) ? s.status : 'ACTIVE';
      _employment =
          _employmentTypes.contains(s.employmentType) ? s.employmentType : 'PERMANENT';
      _deptId = (s.departmentId != null && s.departmentId!.isNotEmpty)
          ? s.departmentId
          : null;

      final cid = _college;
      if (cid.isNotEmpty) {
        final academic = ref.read(collegeAcademicProvider.notifier);
        await academic.loadDepartments(cid);
        if (mounted) _departments = academic.departments;
      }
      if (mounted) setState(() => _loading = false);
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _snack('Error: $e');
      }
    }
  }

  Future<void> _save() async {
    if (_nameCtrl.text.trim().isEmpty) {
      _snack('Name is required');
      return;
    }
    setState(() => _saving = true);
    final body = <String, dynamic>{
      'name': _nameCtrl.text.trim(),
      'email': _emailCtrl.text.trim().isEmpty ? null : _emailCtrl.text.trim(),
      'phone': _phoneCtrl.text.trim().isEmpty ? null : _phoneCtrl.text.trim(),
      'role': _role,
      'status': _status,
      'employmentType': _employment,
      'designation':
          _designationCtrl.text.trim().isEmpty ? null : _designationCtrl.text.trim(),
      'departmentId': _deptId,
      'dateOfJoining': _dobCtrl.text.trim().isEmpty ? null : _dobCtrl.text.trim(),
      'salary': _salaryCtrl.text.trim().isEmpty ? null : int.tryParse(_salaryCtrl.text.trim()),
      'address': _addressCtrl.text.trim().isEmpty ? null : _addressCtrl.text.trim(),
      'qualifications': _qualCtrl.text.trim().isEmpty ? null : _qualCtrl.text.trim(),
      'experienceYears':
          _expCtrl.text.trim().isEmpty ? null : int.tryParse(_expCtrl.text.trim()),
      'emergencyContact':
          _emergencyCtrl.text.trim().isEmpty ? null : _emergencyCtrl.text.trim(),
    };
    try {
      await ref.read(staffRepositoryProvider).updateStaff(
            widget.id,
            body,
            overrideCollegeId: widget.collegeId,
          );
      if (mounted) {
        _snack('Staff updated');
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
        title: const Text('Edit Staff',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.primary))
            : SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  20, 16, 20, 16 + MediaQuery.of(context).padding.bottom,
                ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _field('Name', _nameCtrl),
                  const SizedBox(height: 12),
                  _field('Email', _emailCtrl),
                  const SizedBox(height: 12),
                  _field('Phone', _phoneCtrl),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                          child: _dropdown('Role', _role, _staffRoles,
                              (v) => setState(() => _role = v!))),
                      const SizedBox(width: 12),
                      Expanded(
                          child: _dropdown('Status', _status, _staffStatuses,
                              (v) => setState(() => _status = v!))),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _dropdown('Employment Type', _employment, _employmentTypes,
                      (v) => setState(() => _employment = v!)),
                  const SizedBox(height: 12),
                  _departmentDropdown(),
                  const SizedBox(height: 12),
                  _field('Designation', _designationCtrl),
                  const SizedBox(height: 12),
                  _field('Date of Joining (YYYY-MM-DD)', _dobCtrl),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: _field('Salary', _salaryCtrl)),
                      const SizedBox(width: 12),
                      Expanded(child: _field('Experience (years)', _expCtrl)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _field('Qualifications', _qualCtrl),
                  const SizedBox(height: 12),
                  _field('Address', _addressCtrl),
                  const SizedBox(height: 12),
                  _field('Emergency Contact', _emergencyCtrl),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton(
                      onPressed: _saving ? null : _save,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.textOnPrimary,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      child: _saving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white))
                          : const Text('Save Changes',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 15)),
                    ),
                  ),
                ],
            ),
          ),
        ),
    );
  }

  Widget _field(String label, TextEditingController c) {
    return TextField(
      controller: c,
      decoration: _dec(label),
    );
  }

  Widget _dropdown(String label, String value, List<String> items,
      ValueChanged<String?> onChanged) {
    return DropdownButtonFormField<String>(
      value: value,
      isExpanded: true,
      decoration: _dec(label),
      items: items
          .map((e) => DropdownMenuItem(
              value: e,
              child: Text(e.replaceAll('_', ' '),
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 13.5, fontWeight: FontWeight.w600))))
          .toList(),
      onChanged: onChanged,
    );
  }

  Widget _departmentDropdown() {
    return DropdownButtonFormField<String>(
      value: _deptId,
      isExpanded: true,
      decoration: _dec('Department'),
      items: _departments
          .map((d) => DropdownMenuItem(
              value: d.id,
              child: Text(d.name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 13.5, fontWeight: FontWeight.w600))))
          .toList(),
      onChanged: (v) => setState(() => _deptId = v),
    );
  }

  InputDecoration _dec(String label) => InputDecoration(
        labelText: label,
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