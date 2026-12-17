import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../providers/college_academic_provider.dart';
import '../widgets/academic_widgets.dart';
import '../../data/models/academic_models.dart';

class AcademicYearFormPage extends ConsumerStatefulWidget {
  final String collegeId;
  final AcademicYearItem? year; // null = create, non-null = edit
  final String? yearId; // optional ID for edit-by-id (router passes only id)

  const AcademicYearFormPage({
    super.key,
    required this.collegeId,
    this.year,
    this.yearId,
  });

  @override
  ConsumerState<AcademicYearFormPage> createState() => _AcademicYearFormPageState();
}

class _AcademicYearFormPageState extends ConsumerState<AcademicYearFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _startCtrl = TextEditingController();
  final _endCtrl = TextEditingController();
  bool _isCurrent = false;
  String _status = 'ACTIVE';
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    if (widget.year != null) {
      _populate(widget.year!);
    } else if (widget.yearId != null) {
      // Edit-by-id: load from list after frame
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadById());
    }
  }

  void _populate(AcademicYearItem y) {
    _nameCtrl.text = y.name;
    _startCtrl.text = y.startDate.toIso8601String().substring(0, 10);
    _endCtrl.text = y.endDate.toIso8601String().substring(0, 10);
    _isCurrent = y.isCurrent;
    _status = y.status;
  }

  Future<void> _loadById() async {
    if (!mounted || widget.yearId == null) return;
    final notifier = ref.read(collegeAcademicProvider.notifier);
    if (notifier.years.isEmpty) {
      await notifier.loadAcademicYears(widget.collegeId);
    }
    if (!mounted) return;
    final found = notifier.years.where((y) => y.id == widget.yearId).firstOrNull;
    if (found != null) {
      setState(() => _populate(found));
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _startCtrl.dispose();
    _endCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    final notifier = ref.read(collegeAcademicProvider.notifier);
    final isEdit = widget.year != null || widget.yearId != null;
    final yearId = widget.year?.id ?? widget.yearId;
    bool ok;
    if (!isEdit) {
      ok = (await notifier.createAcademicYear(
        collegeId: widget.collegeId,
        name: _nameCtrl.text.trim(),
        startDate: _startCtrl.text.trim(),
        endDate: _endCtrl.text.trim(),
        isCurrent: _isCurrent,
        status: _status,
      )) != null;
    } else {
      ok = await notifier.updateAcademicYear(
        collegeId: widget.collegeId,
        yearId: yearId!,
        name: _nameCtrl.text.trim(),
        startDate: _startCtrl.text.trim(),
        endDate: _endCtrl.text.trim(),
        isCurrent: _isCurrent,
        status: _status,
      );
    }

    if (mounted) {
      setState(() => _isSaving = false);
      if (ok) {
        showAcademicSnackBar(context,
            message: isEdit ? 'Year updated' : 'Year created');
        context.pop(true);
      } else {
        showAcademicSnackBar(context, message: 'Save failed', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.year != null || widget.yearId != null;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(isEdit ? 'Edit Academic Year' : 'Add Academic Year',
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
              label: 'Academic Year Name',
              hint: 'e.g. 2026-2027',
              icon: Icons.calendar_today_rounded,
              validator: (v) => v == null || v.trim().isEmpty ? 'Name is required' : null,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Start Date',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                            letterSpacing: 0.4,
                          )),
                      const SizedBox(height: 8),
                      InkWell(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: DateTime.now(),
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null && mounted) {
                            _startCtrl.text = '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
                          }
                        },
                        child: AcademicFormField(
                          controller: _startCtrl,
                          label: 'Start Date',
                          hint: 'YYYY-MM-DD',
                          icon: Icons.calendar_today_rounded,
                          validator: (v) => v == null || v.trim().isEmpty ? 'Start date required' : null,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('End Date',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                            letterSpacing: 0.4,
                          )),
                      const SizedBox(height: 8),
                      InkWell(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: DateTime.now(),
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035),
                          );
                          if (picked != null && mounted) {
                            _endCtrl.text = '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
                          }
                        },
                        child: AcademicFormField(
                          controller: _endCtrl,
                          label: 'End Date',
                          hint: 'YYYY-MM-DD',
                          icon: Icons.calendar_today_rounded,
                          validator: (v) => v == null || v.trim().isEmpty ? 'End date required' : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text('Status',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                          letterSpacing: 0.4,
                        )),
                    const Spacer(),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: ['ACTIVE', 'UPCOMING', 'ENDED'].map((s) {
                    final selected = _status == s;
                    return ChoiceChip(
                      label: Text(s,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: selected ? Colors.white : AppColors.textMuted,
                          )),
                      selected: selected,
                      onSelected: (v) => setState(() => _status = s),
                      backgroundColor: AppColors.surface,
                      selectedColor: _statusColor(s),
                      labelStyle: const TextStyle(fontSize: 12),
                    );
                  }).toList(),
                ),
              ],
            ),
            const SizedBox(height: 16),
            AcademicCard(
              bordered: false,
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Text('Set as Current Year',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      )),
                  const Spacer(),
                  Switch(
                    value: _isCurrent,
                    onChanged: (v) => setState(() => _isCurrent = v),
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
                    : Text(isEdit ? 'Update Year' : 'Create Year',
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

  Color _statusColor(String s) {
    switch (s.toUpperCase()) {
      case 'ACTIVE': return AppColors.success;
      case 'UPCOMING': return AppColors.accent;
      case 'ENDED': return AppColors.danger;
      default: return AppColors.textMuted;
    }
  }
}

