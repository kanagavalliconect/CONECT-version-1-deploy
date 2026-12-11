import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../college_academic/data/college_academic_api.dart';
import '../../../college_academic/data/models/academic_models.dart';
import '../../data/models/notification_model.dart';
import '../../data/notifications_repository.dart';

class AnnouncementFormPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const AnnouncementFormPage({super.key, this.collegeId});
  @override
  ConsumerState<AnnouncementFormPage> createState() => _AnnouncementFormPageState();
}

class _AnnouncementFormPageState extends ConsumerState<AnnouncementFormPage> {
  String get _college =>
      widget.collegeId ?? ref.read(authProvider).user?.collegeId ?? '';

  final _titleCtrl = TextEditingController();
  final _msgCtrl = TextEditingController();
  String _category = 'GENERAL';
  String _audience = 'ALL';
  String _priority = 'NORMAL';
  String? _deptId;
  String? _courseId;
  Uint8List? _attachment;

  List<Department> _departments = [];
  List<Course> _courses = [];
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _msgCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final cid = _college;
    if (cid.isEmpty) {
      setState(() => _loading = false);
      return;
    }
    try {
      final api = CollegeAcademicApi.instance;
      final r = await Future.wait([api.listDepartments(cid), api.listCourses(cid)]);
      if (mounted) {
        setState(() {
          _departments = r[0] as List<Department>;
          _courses = r[1] as List<Course>;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _snack('Error: $e');
      }
    }
  }

  Future<void> _pickFile() async {
    final res = await FilePicker.pickFiles(withData: true);
    if (res == null || res.files.isEmpty) return;
    final b = res.files.single.bytes;
    if (b != null) setState(() => _attachment = b);
  }

  Future<void> _submit() async {
    if (_titleCtrl.text.trim().isEmpty || _msgCtrl.text.trim().isEmpty) {
      _snack('Title and message are required');
      return;
    }
    setState(() => _saving = true);
    try {
      await notificationsRepositoryProvider.createAnnouncement(
        {
          'title': _titleCtrl.text.trim(),
          'message': _msgCtrl.text.trim(),
          'category': _category,
          'audience': _audience,
          'priority': _priority,
          'departmentId': _deptId ?? '',
          'courseId': _courseId ?? '',
        },
        attachment: _attachment,
        overrideCollegeId: _college.isEmpty ? null : _college,
      );
      if (mounted) {
        _snack('Announcement sent');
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
        title: const Text('New Announcement',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 40),
              children: [
                _field('Title', _titleCtrl, required: true),
                const SizedBox(height: 12),
                _field('Message', _msgCtrl, required: true, multiline: true),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                        child: _dropdown('Category', _category,
                            CommOptions.categories.map((c) => MapEntry(c, c)).toList(),
                            (v) => setState(() => _category = v ?? 'GENERAL'))),
                    const SizedBox(width: 12),
                    Expanded(
                        child: _dropdown('Audience', _audience,
                            CommOptions.audiences.map((a) => MapEntry(a, a)).toList(),
                            (v) => setState(() => _audience = v ?? 'ALL'))),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                        child: _dropdown('Department', _deptId,
                            _departments.map((d) => MapEntry(d.id, d.name)).toList(),
                            (v) => setState(() {
                              _deptId = v;
                              _courseId = null;
                            }))),
                    const SizedBox(width: 12),
                    Expanded(
                        child: _dropdown(
                            'Course',
                            _courseId,
                            _courses
                                .where((c) => _deptId == null || c.departmentId == _deptId)
                                .map((c) => MapEntry(c.id, c.name))
                                .toList(),
                            (v) => setState(() => _courseId = v))),
                  ],
                ),
                const SizedBox(height: 12),
                _dropdown('Priority', _priority,
                    const [MapEntry('NORMAL', 'Normal'), MapEntry('HIGH', 'High')],
                    (v) => setState(() => _priority = v ?? 'NORMAL')),
                const SizedBox(height: 12),
                InkWell(
                  onTap: _pickFile,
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
                        Icon(_attachment == null ? Icons.attach_file_rounded : Icons.check_circle,
                            color: _attachment == null ? AppColors.primary : AppColors.success),
                        const SizedBox(width: 12),
                        Text(_attachment == null ? 'Attach file (optional)' : 'Attachment selected',
                            style: const TextStyle(fontSize: 14, color: AppColors.textPrimary)),
                      ],
                    ),
                  ),
                ),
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
                        : const Text('Send Announcement',
                            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _field(String label, TextEditingController c,
      {bool required = false, bool multiline = false}) {
    return TextFormField(
      controller: c,
      maxLines: multiline ? 4 : 1,
      validator: required ? (v) => (v == null || v.trim().isEmpty) ? 'Required' : null : null,
      decoration: _dec(label),
      style: const TextStyle(fontSize: 14),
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
              value: e.key,
              child: Text(e.value,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600))))
          .toList(),
      onChanged: items.isEmpty ? null : onChanged,
    );
  }

  InputDecoration _dec(String label) => InputDecoration(
        labelText: label,
        filled: true,
        fillColor: AppColors.surface,
        isDense: true,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: AppColors.border)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: AppColors.border)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.primary, width: 2)),
      );
}