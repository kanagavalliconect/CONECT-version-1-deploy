import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../providers/college_academic_provider.dart';
import '../widgets/academic_widgets.dart';
import '../../data/models/academic_models.dart';

class DepartmentFormPage extends ConsumerStatefulWidget {
  final String collegeId;
  final Department? department; // null = create, non-null = edit
  final String? deptId; // optional ID for edit-by-id (router passes only id)

  const DepartmentFormPage({
    super.key,
    required this.collegeId,
    this.department,
    this.deptId,
  });

  @override
  ConsumerState<DepartmentFormPage> createState() => _DepartmentFormPageState();
}

class _DepartmentFormPageState extends ConsumerState<DepartmentFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  bool _isActive = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    if (widget.department != null) {
      _populate(widget.department!);
    } else if (widget.deptId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadById());
    }
  }

  void _populate(Department d) {
    _nameCtrl.text = d.name;
    _codeCtrl.text = d.code;
    _descCtrl.text = d.description ?? '';
    _isActive = d.isActive;
  }

  Future<void> _loadById() async {
    if (!mounted || widget.deptId == null) return;
    final notifier = ref.read(collegeAcademicProvider.notifier);
    if (notifier.departments.isEmpty) {
      await notifier.loadDepartments(widget.collegeId);
    }
    if (!mounted) return;
    final found = notifier.departments.where((d) => d.id == widget.deptId).firstOrNull;
    if (found != null) {
      setState(() => _populate(found));
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    final notifier = ref.read(collegeAcademicProvider.notifier);
    final isEdit = widget.department != null || widget.deptId != null;
    final deptId = widget.department?.id ?? widget.deptId;
    bool ok;
    if (!isEdit) {
      ok = (await notifier.createDepartment(
        collegeId: widget.collegeId,
        name: _nameCtrl.text.trim(),
        code: _codeCtrl.text.trim().toUpperCase(),
        description: _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
      )) != null;
    } else {
      ok = await notifier.updateDepartment(
        collegeId: widget.collegeId,
        deptId: deptId!,
        name: _nameCtrl.text.trim(),
        code: _codeCtrl.text.trim().toUpperCase(),
        description: _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
        isActive: _isActive,
      );
    }

    if (mounted) {
      setState(() => _isSaving = false);
      if (ok) {
        showAcademicSnackBar(context,
            message: isEdit
                ? 'Department updated'
                : 'Department created');
        context.pop(true);
      } else {
        showAcademicSnackBar(context, message: 'Save failed', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.department != null || widget.deptId != null;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(isEdit ? 'Edit Department' : 'Add Department',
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
              label: 'Department Name',
              hint: 'e.g. Computer Science',
              icon: Icons.departure_board_rounded,
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Name is required';
                return null;
              },
            ),
            const SizedBox(height: 16),
            AcademicFormField(
              controller: _codeCtrl,
              label: 'Department Code',
              hint: 'e.g. CSE',
              icon: Icons.qr_code_rounded,
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Code is required';
                return null;
              },
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9]')),
              ],
            ),
            const SizedBox(height: 16),
            AcademicFormField(
              controller: _descCtrl,
              label: 'Description',
              hint: 'Optional description',
              icon: Icons.description_rounded,
              maxLines: 3,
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
                    : Text(isEdit ? 'Update Department' : 'Create Department',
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
}


