import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/students_provider.dart';
import '../../../data/models/class_room_model.dart';
import '../../../data/models/class_room_model.dart';

class StudentFormPage extends ConsumerStatefulWidget {
  final String? studentId; // null = create mode
  const StudentFormPage({super.key, this.studentId});

  @override
  ConsumerState<StudentFormPage> createState() => _StudentFormPageState();
}

class _StudentFormPageState extends ConsumerState<StudentFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _admission = TextEditingController();
  final _rollNo = TextEditingController();
  final _password = TextEditingController();
  final _dob = TextEditingController();
  final _address = TextEditingController();
  final _guardianName = TextEditingController();
  final _guardianPhone = TextEditingController();
  final _guardianEmail = TextEditingController();
  String? _classRoomId;
  String? _gender;
  String? _bloodGroup;
  bool _saving = false;

  bool get _isEdit => widget.studentId != null;

  @override
  void initState() {
    super.initState();
    if (_isEdit) _load();
  }

  Future<void> _load() async {
    final s = await ref.read(studentDetailProvider(widget.studentId!).future);
    _name.text = s.name;
    _email.text = s.email;
    _admission.text = s.admissionNo;
    _rollNo.text = s.rollNo ?? '';
    _dob.text = s.dob?.split('T').first ?? '';
    _address.text = s.address ?? '';
    _guardianName.text = s.guardianName ?? '';
    _guardianPhone.text = s.guardianPhone ?? '';
    _guardianEmail.text = s.guardianEmail ?? '';
    _classRoomId = s.classRoomId;
    _gender = s.gender;
    _bloodGroup = s.bloodGroup;
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _admission.dispose();
    _rollNo.dispose();
    _password.dispose();
    _dob.dispose();
    _address.dispose();
    _guardianName.dispose();
    _guardianPhone.dispose();
    _guardianEmail.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final repo = ref.read(studentsRepositoryProvider);
      if (_isEdit) {
        await repo.update(
          widget.studentId!,
          name: _name.text.trim(),
          admissionNo: _admission.text.trim(),
          rollNo: _rollNo.text.trim(),
          classRoomId: _classRoomId,
          dob: _dob.text.trim(),
          gender: _gender,
          bloodGroup: _bloodGroup,
          address: _address.text.trim(),
          guardianName: _guardianName.text.trim(),
          guardianPhone: _guardianPhone.text.trim(),
          guardianEmail: _guardianEmail.text.trim(),
        );
      } else {
        await repo.create(
          name: _name.text.trim(),
          email: _email.text.trim().toLowerCase(),
          admissionNo: _admission.text.trim(),
          password: _password.text.trim(),
          rollNo: _rollNo.text.trim(),
          classRoomId: _classRoomId,
          dob: _dob.text.trim(),
          gender: _gender,
          bloodGroup: _bloodGroup,
          address: _address.text.trim(),
          guardianName: _guardianName.text.trim(),
          guardianPhone: _guardianPhone.text.trim(),
          guardianEmail: _guardianEmail.text.trim(),
        );
      }
      if (mounted) context.pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final classesAsync = ref.watch(classesProvider);

    return Scaffold(
      backgroundColor: t.background,
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _field(t, _name, 'Full Name', required: true),
            _field(
              t,
              _email,
              'Student Email',
              required: !_isEdit,
              enabled: !_isEdit,
              helperText: !_isEdit
                  ? 'Use a unique email for this student. Put the shared parent email in Guardian Email below.'
                  : null,
              validator: !_isEdit
                  ? (value) {
                      final studentEmail = (value ?? '').trim().toLowerCase();
                      final guardianEmail =
                          _guardianEmail.text.trim().toLowerCase();
                      if (studentEmail.isNotEmpty &&
                          studentEmail == guardianEmail) {
                        return 'Enter the parent email in Guardian Email below.';
                      }
                      return null;
                    }
                  : null,
            ),
            if (!_isEdit) _field(t, _password, 'Password (optional)'),
            _field(t, _admission, 'Admission No.', required: true),
            _field(t, _rollNo, 'Roll No.'),
            classesAsync.when(
              loading: () => const SizedBox(),
              error: (_, __) => const SizedBox(),
              data: (classes) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: DropdownButtonFormField<String?>(
                  value: _classRoomId,
                  dropdownColor: t.surface,
                  style: TextStyle(color: t.textPrimary),
                  decoration: _inputDecoration(t, 'Class'),
                  items: [
                    const DropdownMenuItem(
                        value: null, child: Text('No class assigned')),
                    ...classes.map(
                      (c) =>
                          DropdownMenuItem(value: c.id, child: Text(c.label)),
                    ),
                  ],
                  onChanged: (v) => setState(() => _classRoomId = v),
                ),
              ),
            ),
            _field(t, _dob, 'Date of Birth (YYYY-MM-DD)'),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: DropdownButtonFormField<String?>(
                value: _gender,
                dropdownColor: t.surface,
                style: TextStyle(color: t.textPrimary),
                decoration: _inputDecoration(t, 'Gender'),
                items: const [
                  DropdownMenuItem(value: null, child: Text('Not specified')),
                  DropdownMenuItem(value: 'Male', child: Text('Male')),
                  DropdownMenuItem(value: 'Female', child: Text('Female')),
                  DropdownMenuItem(value: 'Other', child: Text('Other')),
                ],
                onChanged: (v) => setState(() => _gender = v),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: DropdownButtonFormField<String?>(
                value: _bloodGroup,
                dropdownColor: t.surface,
                style: TextStyle(color: t.textPrimary),
                decoration: _inputDecoration(t, 'Blood Group'),
                items: const [
                  DropdownMenuItem(value: null, child: Text('Unknown')),
                  DropdownMenuItem(value: 'A+', child: Text('A+')),
                  DropdownMenuItem(value: 'A-', child: Text('A-')),
                  DropdownMenuItem(value: 'B+', child: Text('B+')),
                  DropdownMenuItem(value: 'B-', child: Text('B-')),
                  DropdownMenuItem(value: 'O+', child: Text('O+')),
                  DropdownMenuItem(value: 'O-', child: Text('O-')),
                  DropdownMenuItem(value: 'AB+', child: Text('AB+')),
                  DropdownMenuItem(value: 'AB-', child: Text('AB-')),
                ],
                onChanged: (v) => setState(() => _bloodGroup = v),
              ),
            ),
            _field(t, _address, 'Address', maxLines: 2),
            _sectionLabel(t, 'Guardian'),
            _field(t, _guardianName, 'Guardian Name'),
            _field(t, _guardianPhone, 'Guardian Phone'),
            _field(t, _guardianEmail, 'Guardian Email'),
            if (!_isEdit)
              Padding(
                padding: const EdgeInsets.only(bottom: 14, left: 2, right: 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline_rounded, size: 16, color: t.textMuted),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        'Use the same guardian email for siblings. One Parent Portal account will be shared; the parent can set a password using Forgot Password.',
                        style: TextStyle(
                          color: t.textMuted,
                          fontSize: 11,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 20),
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: _saving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: t.primary,
                  foregroundColor: t.textOnPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _saving
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: t.textOnPrimary,
                        ),
                      )
                    : Text(
                        _isEdit ? 'Save Changes' : 'Create Student',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(ThemeTokens t, String text) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 12, 0, 8),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: t.textMuted,
            letterSpacing: 0.5,
          ),
        ),
      );

  Widget _field(
    ThemeTokens t,
    TextEditingController c,
    String label, {
    bool required = false,
    bool enabled = true,
    int maxLines = 1,
    String? helperText,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: c,
        enabled: enabled,
        maxLines: maxLines,
        style: TextStyle(color: t.textPrimary),
        validator: (value) {
          if (required && (value == null || value.trim().isEmpty)) {
            return '$label is required';
          }
          return validator?.call(value);
        },
        decoration: _inputDecoration(t, label, required: required)
            .copyWith(helperText: helperText),
      ),
    );
  }

  InputDecoration _inputDecoration(ThemeTokens t, String label,
      {bool required = false}) {
    return InputDecoration(
      labelText: required ? '$label *' : label,
      labelStyle: TextStyle(color: t.textMuted),
      filled: true,
      fillColor: t.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: t.border, width: 1.2),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: t.border, width: 1.2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: t.primary, width: 1.8),
      ),
    );
  }
}
