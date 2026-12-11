import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/app_drawer.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../college_academic/data/models/academic_models.dart';
import '../../../college_academic/presentation/providers/college_academic_provider.dart';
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

/// StaffStatus enum values matching Prisma schema
const List<String> _staffStatuses = [
  'ACTIVE',
  'ON_LEAVE',
  'SUSPENDED',
  'RESIGNED',
  'TERMINATED',
];

/// EmploymentType enum values matching Prisma schema
const List<String> _employmentTypes = [
  'PERMANENT',
  'CONTRACTUAL',
  'PART_TIME',
  'GUEST_VISITING',
];

class StaffAddPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const StaffAddPage({super.key, this.collegeId});

  @override
  ConsumerState<StaffAddPage> createState() => _StaffAddPageState();
}

class _StaffAddPageState extends ConsumerState<StaffAddPage> {
  final _formKey = GlobalKey<FormState>();
  final _employeeIdCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _designationCtrl = TextEditingController();
  final _salaryCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _qualificationsCtrl = TextEditingController();
  final _experienceYearsCtrl = TextEditingController();
  final _emergencyContactCtrl = TextEditingController();

  List<Department> _departments = [];
  String? _selectedDeptId;
  bool _loadingDepts = false;

  String _selectedRole = 'LECTURER';
  String _selectedStatus = 'ACTIVE';
  String _selectedEmploymentType = 'PERMANENT';
  bool _createUserAccount = false;
  final _passwordCtrl = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _employeeIdCtrl.dispose();
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _designationCtrl.dispose();
    _salaryCtrl.dispose();
    _addressCtrl.dispose();
    _qualificationsCtrl.dispose();
    _experienceYearsCtrl.dispose();
    _emergencyContactCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadDepartments();
  }

  Future<void> _loadDepartments() async {
    final collegeId = widget.collegeId ??
        ref.read(authProvider).user?.collegeId;
    if (collegeId == null || collegeId.isEmpty) return;
    setState(() => _loadingDepts = true);
    try {
      final academic = ref.read(collegeAcademicProvider.notifier);
      await academic.loadDepartments(collegeId);
      if (mounted) setState(() => _departments = academic.departments);
    } catch (_) {
      // non-fatal; dropdown simply stays empty
    } finally {
      if (mounted) setState(() => _loadingDepts = false);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final repo = ref.read(staffRepositoryProvider);
      await repo.createStaff({
        'employeeId': _employeeIdCtrl.text.trim(),
        'name': _nameCtrl.text.trim(),
        'email': _emailCtrl.text.trim().isEmpty ? null : _emailCtrl.text.trim(),
        'phone': _phoneCtrl.text.trim().isEmpty ? null : _phoneCtrl.text.trim(),
        'role': _selectedRole,
        'departmentId': _selectedDeptId,
        'designation': _designationCtrl.text.trim().isEmpty ? null : _designationCtrl.text.trim(),
        'employmentType': _selectedEmploymentType,
        'status': _selectedStatus,
        'salary': _salaryCtrl.text.trim().isEmpty ? null : int.tryParse(_salaryCtrl.text),
        'address': _addressCtrl.text.trim().isEmpty ? null : _addressCtrl.text.trim(),
        'qualifications': _qualificationsCtrl.text.trim().isEmpty ? null : _qualificationsCtrl.text.trim(),
        'experienceYears': _experienceYearsCtrl.text.trim().isEmpty ? null : int.tryParse(_experienceYearsCtrl.text),
        'emergencyContact': _emergencyContactCtrl.text.trim().isEmpty ? null : _emergencyContactCtrl.text.trim(),
        'createUserAccount': _createUserAccount,
        if (_createUserAccount) 'userPassword': _passwordCtrl.text.trim(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Staff member created successfully'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, true);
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

  Widget _textField(String label, TextEditingController ctrl, String hint,
      {String? Function(String?)? validator, bool readOnly = false, TextInputType? keyboardType, bool obscureText = false}) {
    return TextFormField(
      controller: ctrl,
      validator: validator,
      readOnly: readOnly,
      keyboardType: keyboardType,
      obscureText: obscureText,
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

  Widget _dropdown(String label, String value, List<String> items, ValueChanged<String?> onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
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
              value: value,
              items: items.map((item) {
                return DropdownMenuItem<String>(
                  value: item,
                  child: Text(
                    item.replaceAll('_', ' ').toTitleCase(),
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                );
              }).toList(),
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }

  Widget _departmentDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Department',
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
          child: _loadingDepts
              ? const SizedBox(
                  height: 48,
                  child: Center(
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                )
              : DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    value: _selectedDeptId,
                    hint: Text(
                      _departments.isEmpty ? 'No departments' : 'Select department',
                      style: const TextStyle(
                          fontSize: 13.5, color: AppColors.textMuted),
                    ),
                    items: _departments
                        .map((d) => DropdownMenuItem<String>(
                              value: d.id,
                              child: Text('${d.name} (${d.code})',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600)),
                            ))
                        .toList(),
                    onChanged: (v) => setState(() => _selectedDeptId = v),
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
          'Add Staff Member',
          style: TextStyle(color: AppColors.textWhite, fontWeight: FontWeight.w800, fontSize: 18),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        iconTheme: const IconThemeData(color: AppColors.textWhite),
        actions: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_rounded, color: AppColors.textWhite),
            onPressed: () => context.pop(),
            tooltip: 'Back',
          ),
        ],
      ),
      drawer: const AppDrawer(),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Staff Information',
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
                      child: _textField('Employee ID', _employeeIdCtrl, 'Enter employee ID',
                          validator: (v) => v!.isEmpty ? 'Required' : null),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _textField('Full Name', _nameCtrl, 'Enter full name',
                          validator: (v) => v!.isEmpty ? 'Required' : null),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(child: _dropdown('Role', _selectedRole, _staffRoles, (v) => setState(() => _selectedRole = v!))),
                    const SizedBox(width: 12),
                    Expanded(child: _dropdown('Status', _selectedStatus, _staffStatuses, (v) => setState(() => _selectedStatus = v!))),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(child: _dropdown('Employment Type', _selectedEmploymentType, _employmentTypes, (v) => setState(() => _selectedEmploymentType = v!))),
                    const SizedBox(width: 12),
                    Expanded(child: _departmentDropdown()),
                  ],
                ),
                const SizedBox(height: 16),
                _textField('Designation', _designationCtrl, 'Enter designation'),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _textField('Email', _emailCtrl, 'Enter email'),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _textField('Phone', _phoneCtrl, 'Enter phone', keyboardType: TextInputType.phone),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _textField('Salary', _salaryCtrl, 'Enter salary', keyboardType: TextInputType.number),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _textField('Experience (Years)', _experienceYearsCtrl, 'e.g. 5', keyboardType: TextInputType.number),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _textField('Address', _addressCtrl, 'Enter address'),
                const SizedBox(height: 16),
                _textField('Qualifications', _qualificationsCtrl, 'Enter qualifications'),
                const SizedBox(height: 16),
                _textField('Emergency Contact', _emergencyContactCtrl, 'Enter emergency contact'),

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
                            'Create User Account for Staff',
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
                        _textField('Password', _passwordCtrl, 'Set password', obscureText: true),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 32),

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
                        : const Text('Create Staff', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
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
