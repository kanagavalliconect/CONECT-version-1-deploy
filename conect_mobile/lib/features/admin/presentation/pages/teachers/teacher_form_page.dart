import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/teachers_provider.dart';
import '../../providers/students_provider.dart' show classesProvider;

class TeacherFormPage extends ConsumerStatefulWidget {
  final String? teacherId; // null = create
  const TeacherFormPage({super.key, this.teacherId});

  @override
  ConsumerState<TeacherFormPage> createState() => _TeacherFormPageState();
}

class _TeacherFormPageState extends ConsumerState<TeacherFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _employeeNo = TextEditingController();
  final _password = TextEditingController();
  final _qualification = TextEditingController();
  final _specialization = TextEditingController();
  final _joiningDate = TextEditingController();
  final _subjectsCtrl = TextEditingController();
  final Set<String> _selectedClassIds = {};
  bool _loadingTeacher = false;
  bool _saving = false;

  bool get _isEdit => widget.teacherId != null;

  @override
  void initState() {
    super.initState();
    if (_isEdit) _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loadingTeacher = true);
    try {
      final t = await ref.read(teacherDetailProvider(widget.teacherId!).future);
      _name.text = t.name;
      _email.text = t.email;
      _phone.text = t.phone ?? '';
      _employeeNo.text = t.employeeNo;
      _qualification.text = t.qualification ?? '';
      _specialization.text = t.specialization ?? '';
      _joiningDate.text = t.joiningDate?.split('T').first ?? '';
      _subjectsCtrl.text = t.subjects.join(', ');
      _selectedClassIds
        ..clear()
        ..addAll(t.classRoomIds);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _loadingTeacher = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _employeeNo.dispose();
    _password.dispose();
    _qualification.dispose();
    _specialization.dispose();
    _joiningDate.dispose();
    _subjectsCtrl.dispose();
    super.dispose();
  }

  List<String> _parseSubjects() => _subjectsCtrl.text
      .split(',')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final repo = ref.read(teachersRepositoryProvider);
      if (_isEdit) {
        await repo.update(
          widget.teacherId!,
          name: _name.text.trim(),
          email: _email.text.trim().toLowerCase(),
          phone: _phone.text.trim(),
          employeeNo: _employeeNo.text.trim(),
          qualification: _qualification.text.trim(),
          specialization: _specialization.text.trim(),
          joiningDate: _joiningDate.text.trim(),
          subjects: _parseSubjects(),
          classRoomIds: _selectedClassIds.toList(),
        );
      } else {
        await repo.create(
          name: _name.text.trim(),
          email: _email.text.trim().toLowerCase(),
          employeeNo: _employeeNo.text.trim(),
          password: _password.text.trim(),
          qualification: _qualification.text.trim(),
          specialization: _specialization.text.trim(),
          joiningDate: _joiningDate.text.trim(),
          subjects: _parseSubjects(),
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

    return Scaffold(
      backgroundColor: t.background,
      body: Form(
        key: _formKey,
        child: _loadingTeacher
            ? Center(child: CircularProgressIndicator(color: t.primary))
            : ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _field(t, _name, 'Full Name', required: true),
            _field(t, _email, 'Email',
                required: true, keyboardType: TextInputType.emailAddress),
            _field(t, _phone, 'Phone number', keyboardType: TextInputType.phone),
            if (!_isEdit) _field(t, _password, 'Password (optional)'),
            _field(t, _employeeNo, 'Employee No.', required: true),
            _field(t, _qualification, 'Qualification (e.g. M.Sc, B.Ed)'),
            _field(t, _specialization, 'Specialization'),
            _field(t, _joiningDate, 'Joining Date (YYYY-MM-DD)'),
            _field(
              t,
              _subjectsCtrl,
              'Subjects (comma separated)',
              maxLines: 2,
            ),
            const SizedBox(height: 4),
            Text('Assigned classes',
                style: TextStyle(
                    color: t.textPrimary, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            ref.watch(classesProvider).when(
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text('Could not load classes: $e',
                  style: TextStyle(color: t.danger)),
              data: (classes) => Wrap(
                spacing: 8,
                runSpacing: 2,
                children: classes
                    .map((classRoom) => FilterChip(
                          label: Text(classRoom.label),
                          selected: _selectedClassIds.contains(classRoom.id),
                          selectedColor: t.primary.withOpacity(.12),
                          checkmarkColor: t.primary,
                          onSelected: (selected) => setState(() {
                            if (selected) {
                              _selectedClassIds.add(classRoom.id);
                            } else {
                              _selectedClassIds.remove(classRoom.id);
                            }
                          }),
                        ))
                    .toList(),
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
                        _isEdit ? 'Save Changes' : 'Create Teacher',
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

  Widget _field(
    ThemeTokens t,
    TextEditingController c,
    String label, {
    bool required = false,
    bool enabled = true,
    int maxLines = 1,
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: c,
        enabled: enabled,
        maxLines: maxLines,
        keyboardType: keyboardType,
        style: TextStyle(color: t.textPrimary),
        validator: required
            ? (v) =>
                (v == null || v.trim().isEmpty) ? '$label is required' : null
            : null,
        decoration: InputDecoration(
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
        ),
      ),
    );
  }
}
