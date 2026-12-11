import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../college_theme.dart';
import '../../data/college_api.dart';

class AddCollegePage extends StatefulWidget {
  const AddCollegePage({super.key});
  @override
  State<AddCollegePage> createState() => _AddCollegePageState();
}

class _AddCollegePageState extends State<AddCollegePage> {
  final _formKey = GlobalKey<FormState>();
  int _step = 0;
  bool _submitting = false;

  // ── Step 0: College Info ──
  final _nameCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _estYearCtrl = TextEditingController();
  final _websiteCtrl = TextEditingController();
  final _affUnivCtrl = TextEditingController();
  final _addrCtrl = TextEditingController();
  final _districtCtrl = TextEditingController();
  final _stateCtrl = TextEditingController();
  final _pincodeCtrl = TextEditingController();
  final _descCtrl = TextEditingController();

  String _collegeType = 'Engineering';
  String _category = 'OTHER';
  String _accreditation = 'NAAC A++';

  static const _categories = [
    'ENGINEERING', 'ARTS_SCIENCE', 'NURSING', 'MEDICAL', 'POLYTECHNIC', 'OTHER',
  ];

  static const _collegeTypes = [
    'Engineering', 'Arts & Science', 'Medical', 'Polytechnic',
    'University', 'Management', 'Law', 'Pharmacy', 'Nursing',
    'Agriculture', 'Education', 'Architecture',
  ];

  static const _accreditations = [
    'NAAC A++', 'NAAC A+', 'NAAC A', 'NAAC B++',
    'NBA', 'NIRF Top 50', 'NIRF Top 100', 'AICTE Approved', 'Others',
  ];

  // ── Step 1: Management ──
  final _chairmanCtrl = TextEditingController();
  final _principalCtrl = TextEditingController();
  final _officialEmailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  // ── Step 2: Academics (dynamic) ──
  final _academicYearCtrl = TextEditingController(text: '2026-2027');
  String _semesterSystem = 'Semester';
  final List<String> _selectedDepartments = [];
  final List<String> _selectedCourses = [];
  final List<Map<String, String>> _degreeRows = [
    {'level': 'UG', 'program': ''},
  ];
  final _studentCapCtrl = TextEditingController();
  final _staffCapCtrl = TextEditingController();

  static const _departments = [
    'Computer Science', 'Information Technology', 'Mechanical',
    'Electrical', 'Electronics', 'Civil', 'Chemical',
    'Mathematics', 'Physics', 'Chemistry', 'Biology',
    'English', 'Commerce', 'Economics', 'Management',
    'General Medicine', 'Pediatrics', 'Orthopedics', 'Cardiology',
    'Law', 'Pharmacy', 'Nursing',
  ];

  static const _courses = [
    'B.Tech', 'M.Tech', 'B.E.', 'M.E.',
    'B.Sc', 'M.Sc', 'B.A.', 'M.A.',
    'B.Com', 'M.Com', 'BBA', 'MBA',
    'MBBS', 'MD', 'MS', 'B.Pharm', 'M.Pharm',
    'LLB', 'LLM', 'B.Ed', 'M.Ed', 'B.Arch',
  ];

  static const _semesterSystems = ['Semester', 'Trimester', 'Annual'];

  // ── Step 3: Admin ──
  final _adminNameCtrl = TextEditingController();
  final _adminEmailCtrl = TextEditingController();
  final _adminPwdCtrl = TextEditingController();
  final _adminUsernameCtrl = TextEditingController();
  bool _showAdminPwd = false;
  bool _emailAvailable = true;
  bool _checkingEmail = false;

  // ── Step 4: Subscription ──
  String _plan = 'Basic';
  DateTime _subStart = DateTime.now();
  DateTime _subEnd = DateTime.now().add(const Duration(days: 365));
  String _status = 'PENDING';

  static const _plans = ['Basic', 'Standard', 'Premium', 'Custom'];

  @override
  void initState() {
    super.initState();
    _loadCode();
  }

  Future<void> _loadCode() async {
    try {
      final code = await CollegeApi.instance.generateCode();
      if (mounted) _codeCtrl.text = code;
    } catch (_) {}
  }

  @override
  void dispose() {
    for (final c in [
      _nameCtrl, _codeCtrl, _estYearCtrl, _websiteCtrl, _affUnivCtrl,
      _addrCtrl, _districtCtrl, _stateCtrl, _pincodeCtrl, _descCtrl,
      _chairmanCtrl, _principalCtrl, _officialEmailCtrl, _phoneCtrl,
      _academicYearCtrl, _studentCapCtrl, _staffCapCtrl,
      _adminNameCtrl, _adminEmailCtrl, _adminPwdCtrl, _adminUsernameCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _checkEmail() async {
    final email = _adminEmailCtrl.text.trim();
    if (email.isEmpty || !email.contains('@')) return;
    setState(() => _checkingEmail = true);
    try {
      final ok = await CollegeApi.instance.checkAdminEmail(email);
      if (mounted) setState(() => _emailAvailable = ok);
    } catch (_) {
      if (mounted) setState(() => _emailAvailable = true);
    } finally {
      if (mounted) setState(() => _checkingEmail = false);
    }
  }

  void _next() {
    if (_step == 0 && !_validateStep0()) return;
    if (_step == 1 && !_validateStep1()) return;
    if (_step == 2 && !_validateStep2()) return;
    if (_step == 3 && !_validateStep3()) return;
    if (_step < 4) {
      setState(() => _step++);
    } else {
      _submit();
    }
  }

  void _back() {
    if (_step > 0) {
      setState(() => _step--);
    } else {
      context.pop();
    }
  }

  bool _validateStep0() {
    if (_nameCtrl.text.trim().isEmpty) return _err('College name is required');
    if (_codeCtrl.text.trim().isEmpty) return _err('College code is required');
    return true;
  }

  bool _validateStep1() {
    if (_officialEmailCtrl.text.trim().isNotEmpty &&
        !_isEmail(_officialEmailCtrl.text.trim())) {
      return _err('Enter a valid official email');
    }
    return true;
  }

  bool _validateStep2() {
    if (_selectedDepartments.isEmpty) {
      return _err('Select at least one department');
    }
    return true;
  }

  bool _validateStep3() {
    if (_adminNameCtrl.text.trim().length < 2) {
      return _err('Admin name is required');
    }
    if (!_isEmail(_adminEmailCtrl.text.trim())) {
      return _err('Valid admin email is required');
    }
    if (_adminPwdCtrl.text.length < 6) {
      return _err('Admin password must be at least 6 characters');
    }
    final username = _adminUsernameCtrl.text.trim().isEmpty
        ? _adminEmailCtrl.text.split('@').first
        : _adminUsernameCtrl.text.trim();
    if (username.length < 3) {
      return _err('Admin username must be at least 3 characters');
    }
    if (!_emailAvailable) {
      return _err('Admin email is already registered');
    }
    return true;
  }

  bool _isEmail(String v) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v);

  bool _err(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg),
        backgroundColor: CollegeColors.danger,
        behavior: SnackBarBehavior.floating,
      ));
    return false;
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    try {
      final ugPrograms = _degreeRows
          .where((r) => r['level'] == 'UG' && r['program']!.isNotEmpty)
          .map((r) => r['program']!)
          .toList();
      final pgPrograms = _degreeRows
          .where((r) => r['level'] == 'PG' && r['program']!.isNotEmpty)
          .map((r) => r['program']!)
          .toList();
      final phdPrograms = _degreeRows
          .where((r) => r['level'] == 'PhD' && r['program']!.isNotEmpty)
          .map((r) => r['program']!)
          .toList();

      final body = {
        'name': _nameCtrl.text.trim(),
        'code': _codeCtrl.text.trim(),
        'type': _collegeType,
        'category': _category,
        'affiliatedUniversity':
            _affUnivCtrl.text.trim().isEmpty ? null : _affUnivCtrl.text.trim(),
        'accreditation': _accreditation,
        'establishedYear': int.tryParse(_estYearCtrl.text),
        'website':
            _websiteCtrl.text.trim().isEmpty ? null : _websiteCtrl.text.trim(),
        'description':
            _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
        'email': _officialEmailCtrl.text.trim().isEmpty
            ? null
            : _officialEmailCtrl.text.trim(),
        'phone':
            _phoneCtrl.text.trim().isEmpty ? null : _phoneCtrl.text.trim(),
        'addressLine1':
            _addrCtrl.text.trim().isEmpty ? null : _addrCtrl.text.trim(),
        'district':
            _districtCtrl.text.trim().isEmpty ? null : _districtCtrl.text.trim(),
        'state':
            _stateCtrl.text.trim().isEmpty ? null : _stateCtrl.text.trim(),
        'pincode':
            _pincodeCtrl.text.trim().isEmpty ? null : _pincodeCtrl.text.trim(),
        'country': 'India',
        'chairmanName': _chairmanCtrl.text.trim().isEmpty
            ? null
            : _chairmanCtrl.text.trim(),
        'principalName': _principalCtrl.text.trim().isEmpty
            ? null
            : _principalCtrl.text.trim(),
        'academicYear': _academicYearCtrl.text.trim(),
        'departments': _selectedDepartments,
        'courses': _selectedCourses,
        'semesterSystem': _semesterSystem,
        'ugPrograms': ugPrograms,
        'pgPrograms': pgPrograms,
        'phdPrograms': phdPrograms,
        'studentCapacity': int.tryParse(_studentCapCtrl.text),
        'staffCapacity': int.tryParse(_staffCapCtrl.text),
        'subscriptionPlan': _plan,
        'subscriptionStart': _subStart.toIso8601String(),
        'subscriptionEnd': _subEnd.toIso8601String(),
        'status': _status,
        'admin': {
          'name': _adminNameCtrl.text.trim(),
          'email': _adminEmailCtrl.text.trim(),
          'password': _adminPwdCtrl.text,
          'username': _adminUsernameCtrl.text.trim().isEmpty
              ? _adminEmailCtrl.text.split('@').first
              : _adminUsernameCtrl.text.trim(),
        },
        'modules': const [],
      };
      await CollegeApi.instance.create(body);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('College created successfully'),
        backgroundColor: CollegeColors.success,
        behavior: SnackBarBehavior.floating,
      ));
      context.pop(true);
    } catch (e) {
      if (!mounted) return;
      String msg = _extractError(e);
      if (msg.contains('already exists')) msg = 'Code or email already used';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(msg),
        backgroundColor: CollegeColors.danger,
        behavior: SnackBarBehavior.floating,
      ));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  /// Pull a human-readable message out of a Dio 400 validation response.
  /// The backend returns `{ message: string[] }` listing each failed field.
  String _extractError(Object e) {
    final data = e is DioException ? e.response?.data : null;
    if (data is Map) {
      final m = data['message'];
      if (m is List && m.isNotEmpty) return m.join('\n');
      if (m is String && m.isNotEmpty) return m;
    }
    return e.toString();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CollegeColors.background,
      appBar: AppBar(
        foregroundColor: AppColors.textOnPrimary,
        backgroundColor: AppColors.primary,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: _back,
        ),
        title: Text(
          ['College Info', 'Management', 'Academics', 'Admin Account', 'Subscription'][_step],
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18),
        ),
      ),
      body: Column(
        children: [
          _progressBar(),
          Expanded(
            child: Form(
              key: _formKey,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: _stepContent(),
              ),
            ),
          ),
          _bottomBar(),
        ],
      ),
    );
  }

  Widget _progressBar() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Row(
        children: List.generate(5, (i) {
          final active = i <= _step;
          return Expanded(
            child: Container(
              height: 4,
              margin: EdgeInsets.only(right: i < 4 ? 4 : 0),
              decoration: BoxDecoration(
                color: active ? CollegeColors.maroon : CollegeColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _stepContent() {
    switch (_step) {
      case 0: return _step0();
      case 1: return _step1();
      case 2: return _step2();
      case 3: return _step3();
      case 4: return _step4();
      default: return const SizedBox();
    }
  }

  // ═══════════════════════════════════════════════════════════════
  // STEP 0 — College info
  // ═══════════════════════════════════════════════════════════════
  Widget _step0() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('College Information'),
        _field('College Name *', _nameCtrl, hint: 'e.g. Anna Engineering College'),
        _field('College Code *', _codeCtrl, hint: 'COL-2026-0001'),
        _dropdown('College Type', _collegeType, _collegeTypes,
            (v) => setState(() => _collegeType = v!)),
        _dropdown('Category', _category, _categories,
            (v) => setState(() => _category = v!)),
        _field('Affiliated University', _affUnivCtrl, hint: 'e.g. Anna University'),
        _dropdown('Accreditation', _accreditation, _accreditations,
            (v) => setState(() => _accreditation = v!)),
        Row(
          children: [
            Expanded(child: _field('Established Year', _estYearCtrl,
                hint: '1995', numeric: true)),
            const SizedBox(width: 10),
            Expanded(child: _field('Website', _websiteCtrl, hint: 'college.edu')),
          ],
        ),
        _field('Address', _addrCtrl, hint: 'Street, area', maxLines: 2),
        Row(
          children: [
            Expanded(child: _field('District', _districtCtrl, hint: 'District')),
            const SizedBox(width: 10),
            Expanded(child: _field('State', _stateCtrl, hint: 'State')),
          ],
        ),
        Row(
          children: [
            Expanded(child: _field('Pincode', _pincodeCtrl, hint: '600001', numeric: true)),
            const SizedBox(width: 10),
            const Expanded(child: SizedBox()),
          ],
        ),
        _field('Description', _descCtrl, hint: 'Short description', maxLines: 3),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // STEP 1 — Management
  // ═══════════════════════════════════════════════════════════════
  Widget _step1() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Management Information'),
        _field('Chairman / Correspondent', _chairmanCtrl, hint: 'Dr. …'),
        _field('Principal Name', _principalCtrl, hint: 'Dr. …'),
        _field('Official Email', _officialEmailCtrl,
            hint: 'info@college.edu', email: true),
        _field('Contact Number', _phoneCtrl, hint: '+91 …', numeric: true),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // STEP 2 — Academics with DYNAMIC degrees
  // ═══════════════════════════════════════════════════════════════
  Widget _step2() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Academic Information'),

        // Academic year + semester system
        Row(
          children: [
            Expanded(child: _field('Academic Year', _academicYearCtrl, hint: '2026-2027')),
            const SizedBox(width: 10),
            Expanded(
              child: _dropdown('Semester System', _semesterSystem, _semesterSystems,
                  (v) => setState(() => _semesterSystem = v!)),
            ),
          ],
        ),

        const SizedBox(height: 12),
        _sectionLabel('Departments (multi-select)'),
        _chipSelector(_departments, _selectedDepartments, allowCustom: true),

        const SizedBox(height: 12),
        _sectionLabel('Courses offered (multi-select)'),
        _chipSelector(_courses, _selectedCourses, allowCustom: true),

        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _sectionLabel('Degree Programs (UG / PG / PhD)'),
            TextButton.icon(
              onPressed: _addDegreeRow,
              icon: const Icon(Icons.add_circle_outline, size: 16),
              label: const Text('Add Program', style: TextStyle(fontSize: 12)),
              style: TextButton.styleFrom(foregroundColor: CollegeColors.maroon),
            ),
          ],
        ),
        ..._degreeRows.asMap().entries.map((entry) {
          final i = entry.key;
          final row = entry.value;
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Container(
                  width: 82,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: CollegeColors.maroonSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: row['level'],
                      isExpanded: true,
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: CollegeColors.maroon),
                      icon: const Icon(Icons.arrow_drop_down,
                          color: CollegeColors.maroon),
                      items: const [
                        DropdownMenuItem(value: 'UG', child: Text('UG')),
                        DropdownMenuItem(value: 'PG', child: Text('PG')),
                        DropdownMenuItem(value: 'PhD', child: Text('PhD')),
                      ],
                      onChanged: (v) =>
                          setState(() => _degreeRows[i]['level'] = v!),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    initialValue: row['program'],
                    onChanged: (v) => _degreeRows[i]['program'] = v,
                    decoration: _inputDeco('Program name (e.g. B.Tech CSE)'),
                  ),
                ),
                IconButton(
                  onPressed: _degreeRows.length > 1
                      ? () => setState(() => _degreeRows.removeAt(i))
                      : null,
                  icon: const Icon(Icons.remove_circle_outline,
                      color: CollegeColors.danger, size: 20),
                ),
              ],
            ),
          );
        }),

        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
                child: _field('Student Capacity', _studentCapCtrl,
                    hint: '2000', numeric: true)),
            const SizedBox(width: 10),
            Expanded(
                child: _field('Faculty Count', _staffCapCtrl,
                    hint: '120', numeric: true)),
          ],
        ),
      ],
    );
  }

  void _addDegreeRow() {
    setState(() => _degreeRows.add({'level': 'UG', 'program': ''}));
  }

  // ═══════════════════════════════════════════════════════════════
  // STEP 3 — Admin
  // ═══════════════════════════════════════════════════════════════
  Widget _step3() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Primary College Administrator'),
        const Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: Text(
            'This account will have COLLEGE_ADMIN access. Share the password securely.',
            style: TextStyle(fontSize: 12, color: CollegeColors.textMuted),
          ),
        ),
        _field('Admin Name *', _adminNameCtrl, hint: 'Full name'),
        TextFormField(
          controller: _adminEmailCtrl,
          onChanged: (_) => _checkEmail(),
          keyboardType: TextInputType.emailAddress,
          decoration: _inputDeco('Admin Email *', hint: 'admin@college.edu').copyWith(
            suffixIcon: _checkingEmail
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: CollegeColors.maroon),
                    ),
                  )
                : _emailAvailable
                    ? const Icon(Icons.check_circle_outline,
                        color: CollegeColors.success, size: 20)
                    : const Icon(Icons.error_outline,
                        color: CollegeColors.danger, size: 20),
            errorText: _emailAvailable ? null : 'Email already registered',
          ),
        ),
        _field('Username', _adminUsernameCtrl, hint: 'Optional, defaults from email'),
        TextFormField(
          controller: _adminPwdCtrl,
          obscureText: !_showAdminPwd,
          decoration: _inputDeco('Password * (min 6 characters)').copyWith(
            suffixIcon: IconButton(
              icon: Icon(
                _showAdminPwd ? Icons.visibility_off : Icons.visibility,
                size: 20,
                color: CollegeColors.textMuted,
              ),
              onPressed: () => setState(() => _showAdminPwd = !_showAdminPwd),
            ),
          ),
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // STEP 4 — Subscription
  // ═══════════════════════════════════════════════════════════════
  Widget _step4() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Subscription & Status'),
        _dropdown('Subscription Plan', _plan, _plans,
            (v) => setState(() => _plan = v!)),
        _dateRow('Start Date', _subStart,
            (d) => setState(() => _subStart = d)),
        _dateRow('End Date', _subEnd,
            (d) => setState(() => _subEnd = d)),
        _dropdown(
            'Institution Status', _status, const ['PENDING', 'ACTIVE', 'SUSPENDED'],
            (v) => setState(() => _status = v!)),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: CollegeColors.maroonSoft,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: CollegeColors.maroon.withOpacity(0.2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Ready to create',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              const SizedBox(height: 6),
              Text(
                '${_nameCtrl.text} — ${_codeCtrl.text}',
                style: const TextStyle(fontSize: 12, color: CollegeColors.textMuted),
              ),
              const SizedBox(height: 2),
              Text(
                'Admin: ${_adminEmailCtrl.text}',
                style: const TextStyle(fontSize: 12, color: CollegeColors.textMuted),
              ),
              const SizedBox(height: 2),
              Text(
                'Plan: $_plan · Status: $_status',
                style: const TextStyle(fontSize: 12, color: CollegeColors.textMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // HELPERS
  // ═══════════════════════════════════════════════════════════════
  Widget _sectionTitle(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(t,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
      );

  Widget _sectionLabel(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(t,
            style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: CollegeColors.textMuted)),
      );

  Widget _field(String label, TextEditingController ctrl,
      {String? hint, bool numeric = false, bool email = false, int maxLines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: ctrl,
        keyboardType: numeric
            ? TextInputType.number
            : email
                ? TextInputType.emailAddress
                : TextInputType.text,
        maxLines: maxLines,
        decoration: _inputDeco(label, hint: hint),
      ),
    );
  }

  InputDecoration _inputDeco(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle:
          const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: CollegeColors.textMuted),
      hintStyle:
          const TextStyle(fontSize: 13, color: CollegeColors.textMuted),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: CollegeColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: CollegeColors.maroon, width: 1.5),
      ),
    );
  }

  Widget _dropdown(String label, String value, List<String> options,
      ValueChanged<String?> onChanged) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<String>(
        value: value,
        isExpanded: true,
        items: options
            .map((o) => DropdownMenuItem(value: o, child: Text(o)))
            .toList(),
        onChanged: onChanged,
        style: const TextStyle(fontSize: 13, color: CollegeColors.textPrimary),
        decoration: _inputDeco(label),
      ),
    );
  }

  Widget _chipSelector(List<String> options, List<String> selected,
      {bool allowCustom = false}) {
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        ...options.map((o) {
          final on = selected.contains(o);
          return GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() {
                on ? selected.remove(o) : selected.add(o);
              });
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: on ? CollegeColors.maroon : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                    color: on ? CollegeColors.maroon : CollegeColors.border),
              ),
              child: Text(
                o,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: on ? Colors.white : CollegeColors.textPrimary),
              ),
            ),
          );
        }),
        if (allowCustom)
          GestureDetector(
            onTap: () => _showCustomInput(options, selected),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: CollegeColors.maroonSoft,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: CollegeColors.maroon.withOpacity(0.3)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add, size: 14, color: CollegeColors.maroon),
                  SizedBox(width: 3),
                  Text('Custom',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: CollegeColors.maroon)),
                ],
              ),
            ),
          ),
      ],
    );
  }

  void _showCustomInput(List<String> options, List<String> selected) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Add Custom Value'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: _inputDeco('Enter value'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: CollegeColors.maroon),
            onPressed: () {
              final v = ctrl.text.trim();
              if (v.isNotEmpty && !options.contains(v)) options.add(v);
              if (v.isNotEmpty && !selected.contains(v)) selected.add(v);
              Navigator.pop(context);
              setState(() {});
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  Widget _dateRow(String label, DateTime date, ValueChanged<DateTime> onPick) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          final picked = await showDatePicker(
            context: context,
            initialDate: date,
            firstDate: DateTime(2020),
            lastDate: DateTime(2100),
            builder: (c, child) => Theme(
              data: Theme.of(c).copyWith(
                colorScheme: const ColorScheme.light(
                  primary: CollegeColors.maroon,
                  onPrimary: Colors.white,
                ),
              ),
              child: child!,
            ),
          );
          if (picked != null) onPick(picked);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: CollegeColors.border),
          ),
          child: Row(
            children: [
              const Icon(Icons.calendar_today_outlined,
                  size: 16, color: CollegeColors.maroon),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        style: const TextStyle(
                            fontSize: 11,
                            color: CollegeColors.textMuted,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(
                      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_drop_down, color: CollegeColors.maroon),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bottomBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: CollegeColors.border)),
      ),
      child: Row(
        children: [
          if (_step > 0)
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: CollegeColors.maroon,
                  side: const BorderSide(color: CollegeColors.maroon),
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: _back,
                child: const Text('Back'),
              ),
            ),
          if (_step > 0) const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: CollegeColors.maroon,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: _submitting ? null : _next,
              child: _submitting
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.4, color: Colors.white),
                    )
                  : Text(_step == 4 ? 'Create College' : 'Continue'),
            ),
          ),
        ],
      ),
    );
  }
}