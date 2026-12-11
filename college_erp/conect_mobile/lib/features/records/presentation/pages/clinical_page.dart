import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../student/data/models/student_model.dart';
import '../../../student/presentation/providers/student_provider.dart';
import '../../data/records_models.dart';
import '../../data/records_repository.dart';
import '../providers/records_providers.dart';

/// Clinical Management for nursing/medical colleges: rotations, logbook and
/// assessments. Backed by `/api/clinical/*`.
class ClinicalPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const ClinicalPage({super.key, this.collegeId});

  @override
  ConsumerState<ClinicalPage> createState() => _ClinicalPageState();
}

class _ClinicalPageState extends ConsumerState<ClinicalPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tab = TabController(length: 2, vsync: this);

  String? get _cid => (widget.collegeId != null && widget.collegeId!.isNotEmpty)
      ? widget.collegeId
      : null;

  @override
  void initState() {
    super.initState();
    _tab.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(rotationsProvider((studentId: null, collegeId: _cid)));
    ref.invalidate(assessmentsProvider((studentId: null, collegeId: _cid)));
    await ref
        .read(rotationsProvider((studentId: null, collegeId: _cid)).future);
  }

  @override
  Widget build(BuildContext context) {
    final rotationsAsync =
        ref.watch(rotationsProvider((studentId: null, collegeId: _cid)));
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        elevation: 0,
        title: const Text('Clinical Management',
            style: TextStyle(fontWeight: FontWeight.w800)),
        bottom: TabBar(
          controller: _tab,
          indicatorColor: Colors.white,
          indicatorWeight: 3,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
          tabs: const [
            Tab(text: 'Rotations'),
            Tab(text: 'Assessments'),
          ],
        ),
      ),
      body: Stack(
        children: [
          rotationsAsync.when(
            loading: () => const Center(
                child: CircularProgressIndicator(color: AppColors.primary)),
            error: (e, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(e.toString(),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.textMuted)),
              ),
            ),
            data: (rotations) => TabBarView(
              controller: _tab,
              children: [
                _RotationsTab(
                  rotations: rotations,
                  collegeId: _cid,
                  onChanged: _refresh,
                ),
                _AssessmentsTab(
                  rotations: rotations,
                  collegeId: _cid,
                  onChanged: _refresh,
                ),
              ],
            ),
          ),
          Positioned(
            right: 16,
            bottom: 16,
            child: FloatingActionButton.extended(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: Text(_tab.index == 0 ? 'Rotation' : 'Assessment',
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              onPressed: () async {
                if (_tab.index == 0) {
                  final st = await _pickStudent(context);
                  if (st == null || !mounted) return;
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (_) => _RotationDialog(student: st),
                  );
                  if (ok == true) await _refresh();
                } else {
                  final rotations = ref.read(rotationsProvider(
                      (studentId: null, collegeId: _cid))).valueOrNull ??
                      const [];
                  if (rotations.isEmpty) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text(
                                'Create a rotation before adding assessments')),
                      );
                    }
                    return;
                  }
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (_) => _AssessmentDialog(rotations: rotations),
                  );
                  if (ok == true) await _refresh();
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<StudentModel?> _pickStudent(BuildContext context) async {
    return showModalBottomSheet<StudentModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _StudentSearchSheet(),
    );
  }
}

class _RotationsTab extends ConsumerWidget {
  final List<ClinicalRotation> rotations;
  final String? collegeId;
  final Future<void> Function() onChanged;
  const _RotationsTab({
    required this.rotations,
    required this.collegeId,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (rotations.isEmpty) {
      return const _Empty(
        icon: Icons.local_hospital_rounded,
        title: 'No rotations yet',
        subtitle: 'Add a clinical rotation for a student.',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: rotations.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, i) =>
          _RotationCard(rotation: rotations[i], collegeId: collegeId, onChanged: onChanged),
    );
  }
}

class _RotationCard extends ConsumerWidget {
  final ClinicalRotation rotation;
  final String? collegeId;
  final Future<void> Function() onChanged;
  const _RotationCard({
    required this.rotation,
    required this.collegeId,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logKey = (rotationId: rotation.id, collegeId: collegeId);
    final logAsync = ref.watch(logbookProvider(logKey));
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(Icons.local_hospital_rounded,
                    color: AppColors.primary, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(rotation.department,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: AppColors.textPrimary)),
                    Text(
                      rotation.hospital ?? '—',
                      style: const TextStyle(
                          color: AppColors.textMuted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              _Pill(
                text: rotation.status,
                color: rotation.status == 'ACTIVE'
                    ? AppColors.success
                    : AppColors.textMuted,
              ),
              IconButton(
                tooltip: 'Delete',
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
                color: AppColors.danger,
                onPressed: () => _delete(context, ref),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.date_range_rounded,
                  size: 15, color: AppColors.textMuted),
              const SizedBox(width: 6),
              Text(
                '${_fmt(rotation.startDate)} → ${_fmt(rotation.endDate)}',
                style: const TextStyle(
                    color: AppColors.textMuted, fontSize: 12),
              ),
            ],
          ),
          const Divider(height: 20, color: AppColors.border),
          Row(
            children: [
              const Text('Logbook',
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: AppColors.textPrimary)),
              const Spacer(),
              TextButton.icon(
                onPressed: () => _addLog(context, ref),
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text('Add'),
              ),
            ],
          ),
          logAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(8),
              child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2)),
            ),
            error: (e, _) => Text(e.toString(),
                style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
            data: (entries) => entries.isEmpty
                ? const Text('No procedures logged',
                    style: TextStyle(
                        color: AppColors.textMuted, fontSize: 12))
                : Column(
                    children: entries
                        .map((e) => ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.check_circle_rounded,
                                  color: AppColors.success, size: 18),
                              title: Text(e.procedure,
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600)),
                              subtitle: Text(
                                  '${_fmt(e.date)}${e.notes != null ? ' · ${e.notes}' : ''}',
                                  style: const TextStyle(fontSize: 11)),
                            ))
                        .toList(),
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Delete rotation?'),
        content: Text(
            'The ${rotation.department} rotation and its logbook will be removed.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await recordsRepositoryProvider
          .deleteRotation(rotation.id, overrideCollegeId: collegeId);
      await onChanged();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  Future<void> _addLog(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _LogbookDialog(rotation: rotation),
    );
    if (ok == true) {
      ref.invalidate(logbookProvider(
          (rotationId: rotation.id, collegeId: collegeId)));
    }
  }
}

class _AssessmentsTab extends ConsumerWidget {
  final List<ClinicalRotation> rotations;
  final String? collegeId;
  final Future<void> Function() onChanged;
  const _AssessmentsTab({
    required this.rotations,
    required this.collegeId,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async =
        ref.watch(assessmentsProvider((studentId: null, collegeId: collegeId)));
    return async.when(
      loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.primary)),
      error: (e, _) => Center(
          child: Text(e.toString(),
              style: const TextStyle(color: AppColors.textMuted))),
      data: (items) {
        if (items.isEmpty) {
          return const _Empty(
            icon: Icons.assignment_turned_in_rounded,
            title: 'No assessments yet',
            subtitle: 'Record a clinical assessment for a rotation.',
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(14),
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final a = items[i];
            final rot = rotations.where((r) => r.id == a.rotationId)._firstOrNull;
            final pct = a.maxScore > 0 ? (a.score / a.maxScore) * 100 : 0;
            return Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppColors.purple.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(Icons.assignment_turned_in_rounded,
                        color: AppColors.purple, size: 21),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(rot?.department ?? 'Clinical Assessment',
                            style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                                color: AppColors.textPrimary)),
                        Text(
                            '${a.score.toStringAsFixed(0)} / ${a.maxScore.toStringAsFixed(0)}${a.grade != null ? ' · ${a.grade}' : ''}',
                            style: const TextStyle(
                                color: AppColors.textMuted, fontSize: 12)),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: (pct >= 40 ? AppColors.success : AppColors.danger)
                          .withOpacity(0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text('${pct.toStringAsFixed(0)}%',
                        style: TextStyle(
                            color: pct >= 40
                                ? AppColors.success
                                : AppColors.danger,
                            fontWeight: FontWeight.w900,
                            fontSize: 14)),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

// ── Dialogs ───────────────────────────────────────────────────────────────
class _RotationDialog extends StatefulWidget {
  final StudentModel student;
  const _RotationDialog({required this.student});
  @override
  State<_RotationDialog> createState() => _RotationDialogState();
}

class _RotationDialogState extends State<_RotationDialog> {
  final _form = GlobalKey<FormState>();
  final _dept = TextEditingController();
  final _hospital = TextEditingController();
  DateTime _start = DateTime.now();
  DateTime _end = DateTime.now().add(const Duration(days: 30));
  bool _saving = false;

  @override
  void dispose() {
    _dept.dispose();
    _hospital.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await recordsRepositoryProvider.createRotation({
        'studentId': widget.student.id,
        'department': _dept.text.trim(),
        'hospital': _hospital.text.trim().isEmpty
            ? null
            : _hospital.text.trim(),
        'startDate': _start.toIso8601String(),
        'endDate': _end.toIso8601String(),
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: const Text('New Rotation',
          style: TextStyle(fontWeight: FontWeight.w800)),
      content: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.06),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text('Student: ${widget.student.name}',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary)),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _dept,
                decoration: const InputDecoration(
                    labelText: 'Department',
                    hintText: 'e.g. General Medicine'),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Department is required'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _hospital,
                decoration: const InputDecoration(
                    labelText: 'Hospital', hintText: 'Optional'),
              ),
              const SizedBox(height: 10),
              _DateTile(
                label: 'Start',
                date: _start,
                onTap: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _start,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                  );
                  if (d != null) setState(() => _start = d);
                },
              ),
              _DateTile(
                label: 'End',
                date: _end,
                onTap: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _end,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                  );
                  if (d != null) setState(() => _end = d);
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white))
              : const Text('Create'),
        ),
      ],
    );
  }
}

class _LogbookDialog extends StatefulWidget {
  final ClinicalRotation rotation;
  const _LogbookDialog({required this.rotation});
  @override
  State<_LogbookDialog> createState() => _LogbookDialogState();
}

class _LogbookDialogState extends State<_LogbookDialog> {
  final _form = GlobalKey<FormState>();
  final _procedure = TextEditingController();
  final _notes = TextEditingController();
  DateTime _date = DateTime.now();
  bool _saving = false;

  @override
  void dispose() {
    _procedure.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await recordsRepositoryProvider.createLogbook({
        'rotationId': widget.rotation.id,
        'studentId': widget.rotation.studentId,
        'date': _date.toIso8601String(),
        'procedure': _procedure.text.trim(),
        'notes': _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: const Text('Log Procedure',
          style: TextStyle(fontWeight: FontWeight.w800)),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _procedure,
              decoration: const InputDecoration(
                  labelText: 'Procedure', hintText: 'e.g. IV cannulation'),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Procedure is required'
                  : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _notes,
              decoration:
                  const InputDecoration(labelText: 'Notes', hintText: 'Optional'),
              maxLines: 2,
            ),
            const SizedBox(height: 10),
            _DateTile(
              label: 'Date',
              date: _date,
              onTap: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: _date,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2100),
                );
                if (d != null) setState(() => _date = d);
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white))
              : const Text('Save'),
        ),
      ],
    );
  }
}

class _AssessmentDialog extends StatefulWidget {
  final List<ClinicalRotation> rotations;
  const _AssessmentDialog({required this.rotations});
  @override
  State<_AssessmentDialog> createState() => _AssessmentDialogState();
}

class _AssessmentDialogState extends State<_AssessmentDialog> {
  final _form = GlobalKey<FormState>();
  final _score = TextEditingController();
  final _max = TextEditingController(text: '100');
  late String _rotationId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _rotationId = widget.rotations.first.id;
  }

  @override
  void dispose() {
    _score.dispose();
    _max.dispose();
    super.dispose();
  }

  ClinicalRotation get _rot =>
      widget.rotations.firstWhere((r) => r.id == _rotationId);

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final rot = _rot;
      await recordsRepositoryProvider.createAssessment({
        'rotationId': rot.id,
        'studentId': rot.studentId,
        'score': double.tryParse(_score.text.trim()) ?? 0,
        'maxScore': double.tryParse(_max.text.trim()) ?? 100,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: const Text('New Assessment',
          style: TextStyle(fontWeight: FontWeight.w800)),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              value: _rotationId,
              decoration: const InputDecoration(labelText: 'Rotation'),
              items: widget.rotations
                  .map((r) => DropdownMenuItem(
                        value: r.id,
                        child: Text(r.department),
                      ))
                  .toList(),
              onChanged: (v) => setState(() => _rotationId = v ?? _rotationId),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _score,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration:
                  const InputDecoration(labelText: 'Score', hintText: '85'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Score is required' : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _max,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration:
                  const InputDecoration(labelText: 'Max Score', hintText: '100'),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Max score is required'
                  : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white))
              : const Text('Save'),
        ),
      ],
    );
  }
}

// ── Shared bits ───────────────────────────────────────────────────────────
class _DateTile extends StatelessWidget {
  final String label;
  final DateTime date;
  final VoidCallback onTap;
  const _DateTile(
      {required this.label, required this.date, required this.onTap});
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.surfaceAlt,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Text('$label: ',
                  style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary)),
              Text(_fmt(date),
                  style: const TextStyle(color: AppColors.textMuted)),
              const Spacer(),
              const Icon(Icons.calendar_today_rounded,
                  size: 16, color: AppColors.textMuted),
            ],
          ),
        ),
      );
}

class _Pill extends StatelessWidget {
  final String text;
  final Color color;
  const _Pill({required this.text, required this.color});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(text,
            style: TextStyle(
                color: color,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.3)),
      );
}

class _Empty extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  const _Empty(
      {required this.icon, required this.title, required this.subtitle});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.08),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: AppColors.primary, size: 34),
              ),
              const SizedBox(height: 16),
              Text(title,
                  style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: AppColors.textPrimary)),
              const SizedBox(height: 6),
              Text(subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: AppColors.textMuted, fontSize: 13)),
            ],
          ),
        ),
      );
}

class _StudentSearchSheet extends ConsumerStatefulWidget {
  const _StudentSearchSheet();
  @override
  ConsumerState<_StudentSearchSheet> createState() =>
      _StudentSearchSheetState();
}

class _StudentSearchSheetState extends ConsumerState<_StudentSearchSheet> {
  @override
  Widget build(BuildContext context) {
    final async = ref.watch(studentSearchResultsProvider);
    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, controller) => Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Column(
          children: [
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'Search by name or student ID',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: AppColors.surfaceAlt,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: (v) =>
                  ref.read(studentSearchProvider.notifier).state = v,
            ),
            const SizedBox(height: 10),
            Expanded(
              child: async.when(
                loading: () => const Center(
                    child: CircularProgressIndicator(color: AppColors.primary)),
                error: (e, _) => Center(
                    child: Text(e.toString(),
                        style: const TextStyle(color: AppColors.textMuted))),
                data: (res) => res.students.isEmpty
                    ? const Center(
                        child: Text('No students found',
                            style:
                                TextStyle(color: AppColors.textMuted)))
                    : ListView.separated(
                        controller: controller,
                        itemCount: res.students.length,
                        separatorBuilder: (_, __) =>
                            const Divider(height: 1, color: AppColors.border),
                        itemBuilder: (context, i) {
                          final st = res.students[i];
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor:
                                  AppColors.primary.withOpacity(0.10),
                              child: Text(
                                st.name.trim().isNotEmpty
                                    ? st.name.trim().substring(0, 1).toUpperCase()
                                    : '?',
                                style: const TextStyle(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w800),
                              ),
                            ),
                            title: Text(st.name,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary)),
                            subtitle: Text(st.studentId),
                            trailing: const Icon(Icons.chevron_right_rounded,
                                color: AppColors.textMuted),
                            onTap: () => Navigator.pop(context, st),
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _fmt(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

extension _FirstOrNull<E> on Iterable<E> {
  E? get _firstOrNull => isEmpty ? null : first;
}