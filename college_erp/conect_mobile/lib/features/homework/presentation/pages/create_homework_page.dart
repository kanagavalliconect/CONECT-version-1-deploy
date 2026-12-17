import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/homework_models.dart';
import '../../data/homework_repository.dart';

class CreateHomeworkPage extends StatefulWidget {
  final String? collegeId;
  const CreateHomeworkPage({super.key, this.collegeId});

  @override
  State<CreateHomeworkPage> createState() => _CreateHomeworkPageState();
}

class _CreateHomeworkPageState extends State<CreateHomeworkPage> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _instrCtrl = TextEditingController();
  final _resubCtrl = TextEditingController(text: '1');

  List<TeachingAssignmentItem> _assignments = [];
  TeachingAssignmentItem? _selected;

  DateTime _due = DateTime.now().add(const Duration(days: 1));
  bool _allowLate = true;
  bool _loading = false;
  bool _loadingRefs = true;

  final List<Uint8List> _files = [];
  bool _pickingFiles = false;

  @override
  void initState() {
    super.initState();
    _loadAssignments();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _instrCtrl.dispose();
    _resubCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAssignments() async {
    try {
      final list = await homeworkRepositoryProvider
          .myAssignments(overrideCollegeId: widget.collegeId);
      if (mounted) {
        setState(() {
          _assignments = list;
          _loadingRefs = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingRefs = false);
    }
  }

  static const _allowedExts = [
    'pdf', 'png', 'jpg', 'jpeg', 'gif', 'webp',
    'doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx', 'txt',
  ];
  static const _maxFileBytes = 10 * 1024 * 1024;

  Future<void> _pickFiles() async {
    try {
      final res = await FilePicker.pickFiles(
        allowMultiple: true,
        withData: true,
        type: FileType.any,
        allowedExtensions: _allowedExts,
      );
      if (res == null) return;
      final picked = <Uint8List>[];
      for (final f in res.files) {
        final ext = f.extension?.toLowerCase() ?? '';
        if (!_allowedExts.contains(ext)) {
          _snack('${f.name}: file type not allowed');
          continue;
        }
        if (f.size == null || f.size! > _maxFileBytes) {
          _snack('${f.name} exceeds 10 MB');
          continue;
        }
        final bytes = f.bytes;
        if (bytes == null) continue;
        picked.add(bytes);
      }
      if (picked.isEmpty) return;
      setState(() {
        _files.addAll(picked.take(10 - _files.length));
      });
    } catch (e) {
      setState(() => _pickingFiles = false);
      _snack('Could not load file: $e');
    }
  }

  Future<void> _pickDue() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _due,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_due),
    );
    setState(() {
      _due = DateTime(date.year, date.month, date.day,
          time?.hour ?? _due.hour, time?.minute ?? _due.minute);
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selected == null) {
      _snack('Select a class & subject');
      return;
    }
    setState(() => _loading = true);
    try {
      await homeworkRepositoryProvider.create(
        courseOfferingId: _selected!.courseOfferingId,
        semesterId: _selected!.semesterId,
        subjectId: _selected!.subjectId,
        title: _titleCtrl.text.trim(),
        description: _descCtrl.text.trim(),
        instructions:
            _instrCtrl.text.trim().isEmpty ? null : _instrCtrl.text.trim(),
        dueDate: _due.toIso8601String(),
        allowLate: _allowLate,
        maxResubmits: int.tryParse(_resubCtrl.text) ?? 1,
        files: _files,
        overrideCollegeId: widget.collegeId,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) _snack('Error: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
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
        title: const Text('New Homework',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      ),
      body: SafeArea(
        child: _loadingRefs
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.primary))
            : _assignments.isEmpty
                ? _noAssignments()
                : SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      20, 16, 20, 16 + MediaQuery.of(context).padding.bottom,
                    ),
                    child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                            'Assign homework to a class & subject.',
                            style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textMuted)),
                        const SizedBox(height: 16),
                        DropdownButtonFormField<TeachingAssignmentItem>(
                          value: _selected,
                          isExpanded: true,
                          decoration: _dec('Class & Subject', null),
                          items: _assignments
                              .map((a) => DropdownMenuItem(
                                  value: a,
                                  child: Text(a.label,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600))))
                              .toList(),
                          onChanged: (v) => setState(() => _selected = v),
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _titleCtrl,
                          decoration: _dec('Title', 'e.g. Chapter 3 exercises'),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Required'
                              : null,
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _descCtrl,
                          maxLines: 3,
                          decoration: _dec('Description', 'What to do'),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Required'
                              : null,
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _instrCtrl,
                          maxLines: 2,
                          decoration:
                              _dec('Instructions (optional)', 'Extra guidance'),
                        ),
                        const SizedBox(height: 14),
                        _numberField(_resubCtrl, 'Max resubmits'),
                        const SizedBox(height: 14),
                        InkWell(
                          onTap: _pickDue,
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 14),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.event_rounded,
                                    color: AppColors.accent, size: 20),
                                const SizedBox(width: 12),
                                Text('Due ${_fmt(_due)}',
                                    style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textPrimary)),
                                const Spacer(),
                                const Icon(Icons.edit_rounded,
                                    size: 16, color: AppColors.textMuted),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          value: _allowLate,
                          onChanged: (v) => setState(() => _allowLate = v),
                          title: const Text('Allow late submission',
                              style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary)),
                          activeColor: AppColors.primary,
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const Text('Reference files',
                                style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary)),
                            const Spacer(),
                            Text('${_files.length}/10',
                                style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textMuted)),
                          ],
                        ),
                        const SizedBox(height: 10),
                        _filesGrid(),
                        const SizedBox(height: 22),
                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: FilledButton(
                            onPressed:
                                (_loading || _pickingFiles) ? null : _submit,
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: AppColors.textOnPrimary,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                            ),
                            child: _loading
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2.4,
                                        color: Colors.white))
                                : const Text('Assign Homework',
                                    style: TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w800)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
    );
  }

  Widget _noAssignments() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.class_rounded,
                  color: AppColors.primary, size: 34),
            ),
            const SizedBox(height: 16),
            const Text('No classes available',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary)),
            const SizedBox(height: 6),
            const Text(
                'There are no classes and subjects set up for this college yet.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppColors.textMuted)),
          ],
        ),
      ),
    );
  }

  Widget _numberField(TextEditingController c, String label) {
    return TextFormField(
      controller: c,
      keyboardType: TextInputType.number,
      decoration: _dec(label, null),
    );
  }

  Widget _filesGrid() {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        ..._files.asMap().entries.map((e) => Stack(
              alignment: Alignment.topRight,
              children: [
                Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    image: DecorationImage(
                        image: MemoryImage(e.value), fit: BoxFit.cover),
                  ),
                ),
                GestureDetector(
                  onTap: () => setState(() => _files.removeAt(e.key)),
                  child: Container(
                    margin: const EdgeInsets.all(4),
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                        color: Colors.black54, shape: BoxShape.circle),
                    child:
                        const Icon(Icons.close, size: 14, color: Colors.white),
                  ),
                ),
              ],
            )),
        if (_files.length < 10)
          GestureDetector(
            onTap: _pickingFiles ? null : _pickFiles,
            child: Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: _pickingFiles
                  ? const Center(
                      child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: AppColors.primary)))
                  : const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.attach_file_rounded,
                            color: AppColors.primary, size: 24),
                        SizedBox(height: 4),
                        Text('Add',
                            style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textMuted)),
                      ],
                    ),
            ),
          ),
      ],
    );
  }

  InputDecoration _dec(String label, String? hint) => InputDecoration(
        labelText: label,
        hintText: hint,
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

  String _fmt(DateTime d) {
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final hh = d.hour.toString().padLeft(2, '0');
    final mm = d.minute.toString().padLeft(2, '0');
    return '${d.day} ${m[d.month - 1]} ${d.year} · $hh:$mm';
  }
}