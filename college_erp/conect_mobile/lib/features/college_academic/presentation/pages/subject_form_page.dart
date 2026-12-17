import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../providers/college_academic_provider.dart';
import '../widgets/academic_widgets.dart';
import '../../data/models/academic_models.dart';

class SubjectFormPage extends ConsumerStatefulWidget {
  final String collegeId;
  final Subject? subject; // null = create, non-null = edit
  final String? subjectId; // optional ID for edit-by-id (router passes only id)

  const SubjectFormPage({
    super.key,
    required this.collegeId,
    this.subject,
    this.subjectId,
  });

  @override
  ConsumerState<SubjectFormPage> createState() => _SubjectFormPageState();
}

class _SubjectFormPageState extends ConsumerState<SubjectFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  String _type = 'CORE';
  int _credits = 3;
  bool _isActive = true;
  bool _isSaving = false;

  final List<String> _types = ['CORE', 'LANGUAGE', 'ELECTIVE'];

  @override
  void initState() {
    super.initState();
    if (widget.subject != null) {
      _populate(widget.subject!);
    } else if (widget.subjectId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadById());
    }
  }

  void _populate(Subject s) {
    _nameCtrl.text = s.name;
    _codeCtrl.text = s.code;
    _type = s.type;
    _credits = s.credits;
    _isActive = s.isActive;
  }

  Future<void> _loadById() async {
    if (!mounted || widget.subjectId == null) return;
    final notifier = ref.read(collegeAcademicProvider.notifier);
    if (notifier.subjects.isEmpty) {
      await notifier.loadSubjects(widget.collegeId);
    }
    if (!mounted) return;
    final found = notifier.subjects.where((s) => s.id == widget.subjectId).firstOrNull;
    if (found != null) {
      setState(() => _populate(found));
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    final notifier = ref.read(collegeAcademicProvider.notifier);
    final isEdit = widget.subject != null || widget.subjectId != null;
    final subjectId = widget.subject?.id ?? widget.subjectId;
    bool ok;
    if (!isEdit) {
      ok = (await notifier.createSubject(
        collegeId: widget.collegeId,
        name: _nameCtrl.text.trim(),
        code: _codeCtrl.text.trim().toUpperCase(),
        type: _type,
        credits: _credits,
      )) != null;
    } else {
      ok = await notifier.updateSubject(
        collegeId: widget.collegeId,
        subjectId: subjectId!,
        name: _nameCtrl.text.trim(),
        code: _codeCtrl.text.trim().toUpperCase(),
        type: _type,
        credits: _credits,
        isActive: _isActive,
      );
    }

    if (mounted) {
      setState(() => _isSaving = false);
      if (ok) {
        showAcademicSnackBar(context,
            message: isEdit ? 'Subject updated' : 'Subject created');
        context.pop(true);
      } else {
        showAcademicSnackBar(context, message: 'Save failed', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.subject != null || widget.subjectId != null;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(isEdit ? 'Edit Subject' : 'Add Subject',
            style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.5)),
        centerTitle: false,
        elevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
            AcademicFormField(
              controller: _nameCtrl,
              label: 'Subject Name',
              hint: 'e.g. Programming in C',
              icon: Icons.book_rounded,
              validator: (v) => v == null || v.trim().isEmpty ? 'Name is required' : null,
            ),
            const SizedBox(height: 16),
            AcademicFormField(
              controller: _codeCtrl,
              label: 'Subject Code',
              hint: 'e.g. CS101',
              icon: Icons.qr_code_rounded,
              validator: (v) => v == null || v.trim().isEmpty ? 'Code is required' : null,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9]')),
              ],
            ),
            const SizedBox(height: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Subject Type',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                      letterSpacing: 0.4,
                    )),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _types.map((t) {
                    final selected = _type == t;
                    return ChoiceChip(
                      label: Text(t,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: selected ? Colors.white : AppColors.textMuted,
                          )),
                      selected: selected,
                      onSelected: (v) => setState(() => _type = t),
                      backgroundColor: AppColors.surface,
                      selectedColor: _typeColor(_type),
                      labelStyle: const TextStyle(fontSize: 12),
                    );
                  }).toList(),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Credits',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                      letterSpacing: 0.4,
                    )),
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border, width: 1.2),
                  ),
                  child: DropdownButton<int>(
                    value: _credits,
                    isExpanded: true,
                    underline: const SizedBox(),
                    items: List.generate(10, (i) => i + 1)
                        .map((c) => DropdownMenuItem<int>(
                              value: c,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                child: Text('$c credit${c != 1 ? 's' : ''}',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary,
                                    )),
                              ),
                            ))
                        .toList(),
                    onChanged: (v) => setState(() => _credits = v!),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            AcademicCard(
              bordered: false,
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Text('Active',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      )),
                  const Spacer(),
                  Switch(
                    value: _isActive,
                    onChanged: (v) => setState(() => _isActive = v),
                    activeColor: AppColors.primary,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 20, height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.5,
                        ),
                      )
                    : Text(isEdit ? 'Update Subject' : 'Create Subject',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        )),
              ),
            ),
          ],
        ),
      ),
    ),
    );
  }

  Color _typeColor(String type) {
    switch (type.toUpperCase()) {
      case 'CORE': return AppColors.primary;
      case 'LANGUAGE': return AppColors.accent;
      case 'ELECTIVE': return AppColors.purple;
      default: return AppColors.textMuted;
    }
  }
}


