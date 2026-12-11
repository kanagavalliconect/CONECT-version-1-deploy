import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../data/discipline_repository.dart';

class CreateCasePage extends StatefulWidget {
  final String? collegeId;
  const CreateCasePage({super.key, this.collegeId});

  @override
  State<CreateCasePage> createState() => _CreateCasePageState();
}

class _CreateCasePageState extends State<CreateCasePage> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _placeCtrl = TextEditingController();

  String? _studentId;
  String _studentName = '';
  String _severity = 'LOW';
  String _category = 'GENERAL';
  DateTime _incident = DateTime.now();

  final List<Uint8List> _photos = [];
  bool _loading = false;
  bool _uploadingPhotos = false;

  static const _categories = [
    'GENERAL',
    'ATTENDANCE',
    'MISCONDUCT',
    'ACADEMIC',
    'HOSTEL',
    'OTHER'
  ];
  static const _severities = ['LOW', 'MEDIUM', 'HIGH', 'CRITICAL'];

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _placeCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickStudent() async {
    final selected = await showModalBottomSheet<_StudentPick>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _StudentPickerSheet(),
    );
    if (selected != null) {
      setState(() {
        _studentId = selected.id;
        _studentName = selected.name;
      });
    }
  }

  Future<void> _pickPhotos() async {
    try {
      final picker = ImagePicker();
      final imgs = await picker.pickMultiImage(
          maxWidth: 1600, maxHeight: 1600, imageQuality: 80);
      if (imgs.isEmpty) return;
      if (_photos.length + imgs.length > 5) {
        _snack('You can attach up to 5 photos');
      }
      setState(() => _uploadingPhotos = true);
      final bytes = <Uint8List>[];
      for (final img in imgs) {
        final b = await img.readAsBytes();
        bytes.add(b);
      }
      if (mounted) {
        setState(() {
          _photos.addAll(bytes.take(5 - _photos.length));
          _uploadingPhotos = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _uploadingPhotos = false);
        _snack('Could not load image: $e');
      }
    }
  }

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _incident,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (date == null) return;
    if (!mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_incident),
    );
    setState(() {
      _incident = DateTime(
          date.year, date.month, date.day, time?.hour ?? 0, time?.minute ?? 0);
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_studentId == null) {
      _snack('Select a student');
      return;
    }
    setState(() => _loading = true);
    try {
      await disciplineRepositoryProvider.create(
        studentId: _studentId!,
        title: _titleCtrl.text.trim(),
        description: _descCtrl.text.trim(),
        place: _placeCtrl.text.trim(),
        incidentDate: _incident.toIso8601String(),
        category: _category,
        severity: _severity,
        photos: _photos,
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
        title: const Text('New Discipline Case',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Report an incident for admin review.',
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textMuted)),
              const SizedBox(height: 16),
              _studentField(),
              const SizedBox(height: 14),
              TextFormField(
                controller: _titleCtrl,
                decoration: _dec('Incident name', 'e.g. Classroom misconduct'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _descCtrl,
                maxLines: 4,
                decoration: _dec('Description', 'What happened?'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _placeCtrl,
                decoration: _dec('Place', 'Where did it happen?'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(child: _categoryDropdown()),
                  const SizedBox(width: 12),
                  Expanded(child: _severityDropdown()),
                ],
              ),
              const SizedBox(height: 14),
              _dateTimeField(),
              const SizedBox(height: 20),
              Row(
                children: [
                  const Text('Photos',
                      style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary)),
                  const Spacer(),
                  Text('${_photos.length}/5',
                      style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMuted)),
                ],
              ),
              const SizedBox(height: 10),
              _photosGrid(),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: (_loading || _uploadingPhotos) ? null : _submit,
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
                              strokeWidth: 2.4, color: Colors.white))
                      : const Text('Submit Case',
                          style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _studentField() {
    return InkWell(
      onTap: _pickStudent,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            const Icon(Icons.person_search_rounded,
                color: AppColors.accent, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                  _studentId == null ? 'Select student' : _studentName,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight:
                          _studentId == null ? FontWeight.w500 : FontWeight.w700,
                      color: _studentId == null
                          ? AppColors.textMuted
                          : AppColors.textPrimary)),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }

  Widget _categoryDropdown() {
    return DropdownButtonFormField<String>(
      value: _category,
      isExpanded: true,
      decoration: _dec('Category', null),
      items: _categories
          .map((c) => DropdownMenuItem(
              value: c,
              child: Text(c,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600))))
          .toList(),
      onChanged: (v) => setState(() => _category = v ?? 'GENERAL'),
    );
  }

  Widget _severityDropdown() {
    return DropdownButtonFormField<String>(
      value: _severity,
      isExpanded: true,
      decoration: _dec('Severity', null),
      items: _severities
          .map((s) => DropdownMenuItem(
              value: s,
              child: Text(s,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600))))
          .toList(),
      onChanged: (v) => setState(() => _severity = v ?? 'LOW'),
    );
  }

  Widget _dateTimeField() {
    return InkWell(
      onTap: _pickDateTime,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            const Icon(Icons.event_rounded, color: AppColors.accent, size: 20),
            const SizedBox(width: 12),
            Text(_fmt(_incident),
                style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary)),
            const Spacer(),
            const Icon(Icons.edit_rounded, size: 16, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }

  Widget _photosGrid() {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        ..._photos.asMap().entries.map((e) => Stack(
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
                  onTap: () => setState(() => _photos.removeAt(e.key)),
                  child: Container(
                    margin: const EdgeInsets.all(4),
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                        color: Colors.black54, shape: BoxShape.circle),
                    child: const Icon(Icons.close, size: 14, color: Colors.white),
                  ),
                ),
              ],
            )),
        if (_photos.length < 5)
          GestureDetector(
            onTap: _uploadingPhotos ? null : _pickPhotos,
            child: Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: _uploadingPhotos
                  ? const Center(
                      child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: AppColors.primary)))
                  : const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_a_photo_rounded,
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

class _StudentPick {
  final String id;
  final String name;
  const _StudentPick(this.id, this.name);
}

class _StudentPickerSheet extends StatefulWidget {
  const _StudentPickerSheet();
  @override
  State<_StudentPickerSheet> createState() => _StudentPickerSheetState();
}

class _StudentPickerSheetState extends State<_StudentPickerSheet> {
  final _search = TextEditingController();
  List<_StudentPick> _results = [];
  bool _loading = false;

  Future<void> _run(String q) async {
    setState(() => _loading = true);
    try {
      final res = await DioClient.instance.client.get('/students',
          queryParameters: { 'search': q, 'take': 20 });
      final data = res.data as Map<String, dynamic>;
      final raw = (data['data'] as List?) ?? [];
      final list = raw
          .map((e) => _StudentPick(
              e['id']?.toString() ?? '',
              '${e['name'] ?? ''} (${e['studentId'] ?? ''})'))
          .toList();
      if (mounted) setState(() => _results = list);
    } catch (_) {
      if (mounted) setState(() => _results = []);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _run('');
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Container(
        height: 520,
        decoration: const BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: Column(
          children: [
            Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(3)),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _search,
              decoration: InputDecoration(
                hintText: 'Search by name or roll no',
                prefixIcon: const Icon(Icons.search, color: AppColors.textMuted),
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: AppColors.border)),
              ),
              onChanged: _run,
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(color: AppColors.primary))
                  : _results.isEmpty
                      ? const Center(
                          child: Text('No students found',
                              style: TextStyle(color: AppColors.textMuted)))
                      : ListView(
                          children: _results
                              .map((s) => ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        color: AppColors.primary.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Icon(Icons.person,
                                          color: AppColors.primary, size: 20),
                                    ),
                                    title: Text(s.name,
                                        style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.textPrimary)),
                                    onTap: () =>
                                        Navigator.pop(context, s),
                                  ))
                              .toList(),
                        ),
            ),
          ],
        ),
      ),
    );
  }
}