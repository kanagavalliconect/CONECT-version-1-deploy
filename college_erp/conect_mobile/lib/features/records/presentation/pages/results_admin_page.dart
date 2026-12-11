import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../student/data/models/student_model.dart';
import '../../../student/presentation/providers/student_provider.dart';
import '../../data/records_models.dart';
import '../../data/records_repository.dart';
import '../providers/records_providers.dart';
import '../widgets/transcript_view.dart';

String _initial(String name) =>
    name.trim().isNotEmpty ? name.trim().substring(0, 1).toUpperCase() : '?';

/// College-admin screen to record SGPA/CGPA per semester and view transcripts.
/// Backed by `/api/exams/results` + `/api/exams/transcript/:studentId`.
class ResultsAdminPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const ResultsAdminPage({super.key, this.collegeId});

  @override
  ConsumerState<ResultsAdminPage> createState() => _ResultsAdminPageState();
}

class _ResultsAdminPageState extends ConsumerState<ResultsAdminPage> {
  StudentModel? _student;

  String? get _cid => (widget.collegeId != null && widget.collegeId!.isNotEmpty)
      ? widget.collegeId
      : null;

  @override
  Widget build(BuildContext context) {
    final s = _student;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        elevation: 0,
        title: const Text('Results & Transcripts',
            style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: s == null
          ? _StudentPickerCard(onPicked: (st) => setState(() => _student = st))
          : _StudentResults(
              student: s,
              collegeId: _cid,
              onChangeStudent: () => setState(() => _student = null),
            ),
    );
  }
}

class _StudentPickerCard extends ConsumerWidget {
  final ValueChanged<StudentModel> onPicked;
  const _StudentPickerCard({required this.onPicked});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.grade_rounded,
                  color: AppColors.primary, size: 38),
            ),
            const SizedBox(height: 18),
            const Text('Select a student',
                style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                    color: AppColors.textPrimary)),
            const SizedBox(height: 6),
            const Text(
              'Search and choose a student to record or view results.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textMuted, fontSize: 13),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 24, vertical: 14)),
              icon: const Icon(Icons.search_rounded),
              label: const Text('Find Student',
                  style: TextStyle(fontWeight: FontWeight.w800)),
              onPressed: () async {
                final st = await showModalBottomSheet<StudentModel>(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Colors.transparent,
                  builder: (_) => const _StudentSearchSheet(),
                );
                if (st != null) onPicked(st);
              },
            ),
          ],
        ),
      ),
    );
  }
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
    final query = ref.watch(studentSearchProvider);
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
                data: (res) {
                  if (res.students.isEmpty) {
                    return Center(
                      child: Text(
                        query.trim().isEmpty
                            ? 'Type to search students'
                            : 'No students found',
                        style: const TextStyle(color: AppColors.textMuted),
                      ),
                    );
                  }
                  return ListView.separated(
                    controller: controller,
                    itemCount: res.students.length,
                    separatorBuilder: (_, __) =>
                        const Divider(height: 1, color: AppColors.border),
                    itemBuilder: (context, i) {
                      final st = res.students[i];
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: AppColors.primary.withOpacity(0.10),
                          child: Text(
                            st.name.isNotEmpty
                                ? _initial(st.name)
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
                        subtitle: Text(
                            '${st.studentId}${st.course != null ? ' · ${st.course}' : ''}'),
                        trailing: const Icon(Icons.chevron_right_rounded,
                            color: AppColors.textMuted),
                        onTap: () => Navigator.pop(context, st),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StudentResults extends ConsumerWidget {
  final StudentModel student;
  final String? collegeId;
  final VoidCallback onChangeStudent;
  const _StudentResults({
    required this.student,
    required this.collegeId,
    required this.onChangeStudent,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (studentId: student.id, collegeId: collegeId);
    final async = ref.watch(resultsProvider(key));
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () async {
        ref.invalidate(resultsProvider(key));
        await ref.read(resultsProvider(key).future);
      },
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          _StudentHeader(student: student, onChangeStudent: onChangeStudent),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Record Result'),
                  onPressed: () => _edit(context, ref, null),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(color: AppColors.primary)),
                  icon: const Icon(Icons.description_rounded),
                  label: const Text('Transcript'),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => Scaffold(
                        backgroundColor: AppColors.background,
                        appBar: AppBar(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.textOnPrimary,
                          title: const Text('Transcript',
                              style:
                                  TextStyle(fontWeight: FontWeight.w800)),
                        ),
                        body: TranscriptView(
                          studentId: student.id,
                          collegeId: collegeId,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          async.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(40),
              child: Center(
                  child: CircularProgressIndicator(color: AppColors.primary)),
            ),
            error: (e, _) => Padding(
              padding: const EdgeInsets.all(20),
              child: Text(e.toString(),
                  style: const TextStyle(color: AppColors.textMuted)),
            ),
            data: (rows) => rows.isEmpty
                ? _EmptyResults(onAdd: () => _edit(context, ref, null))
                : Column(
                    children: rows
                        .map((r) => _ResultCard(
                              result: r,
                              onEdit: () => _edit(context, ref, r),
                            ))
                        .toList(),
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _edit(
      BuildContext context, WidgetRef ref, ResultSummary? existing) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _ResultDialog(existing: existing),
    );
    if (ok == true) {
      ref.invalidate(resultsProvider(
          (studentId: student.id, collegeId: collegeId)));
    }
  }
}

class _StudentHeader extends StatelessWidget {
  final StudentModel student;
  final VoidCallback onChangeStudent;
  const _StudentHeader({required this.student, required this.onChangeStudent});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.primary, AppColors.primaryLight],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: Colors.white.withOpacity(0.20),
              child: Text(
                student.name.isNotEmpty
                    ? _initial(student.name)
                    : '?',
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(student.name,
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 17)),
                  const SizedBox(height: 3),
                  Text(
                    '${student.studentId}${student.course != null ? ' · ${student.course}' : ''}',
                    style: TextStyle(
                        color: Colors.white.withOpacity(0.85), fontSize: 12),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: onChangeStudent,
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              child: const Text('Change',
                  style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      );
}

class _ResultCard extends StatelessWidget {
  final ResultSummary result;
  final VoidCallback onEdit;
  const _ResultCard({required this.result, required this.onEdit});
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
                color: AppColors.primary.withOpacity(0.10),
                borderRadius: BorderRadius.circular(13),
              ),
              child: const Icon(Icons.grade_rounded,
                  color: AppColors.primary, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Semester ${result.semester}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: AppColors.textPrimary)),
                  const SizedBox(height: 3),
                  Text(result.academicYear,
                      style: const TextStyle(
                          color: AppColors.textMuted, fontSize: 12)),
                ],
              ),
            ),
            _Metric(label: 'SGPA', value: result.sgpa),
            const SizedBox(width: 8),
            _Metric(label: 'CGPA', value: result.cgpa),
            IconButton(
              tooltip: 'Edit',
              icon: const Icon(Icons.edit_rounded, size: 20),
              color: AppColors.textMuted,
              onPressed: onEdit,
            ),
          ],
        ),
      );
}

class _Metric extends StatelessWidget {
  final String label;
  final double? value;
  const _Metric({required this.label, required this.value});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.surfaceAlt,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(label,
                style: const TextStyle(
                    fontSize: 9,
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w700)),
            Text(value?.toStringAsFixed(2) ?? '—',
                style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary)),
          ],
        ),
      );
}

class _EmptyResults extends StatelessWidget {
  final VoidCallback onAdd;
  const _EmptyResults({required this.onAdd});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          children: [
            const Icon(Icons.grade_rounded,
                color: AppColors.textMuted, size: 40),
            const SizedBox(height: 12),
            const Text('No results recorded',
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary)),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Record first result'),
            ),
          ],
        ),
      );
}

class _ResultDialog extends StatefulWidget {
  final ResultSummary? existing;
  const _ResultDialog({this.existing});
  @override
  State<_ResultDialog> createState() => _ResultDialogState();
}

class _ResultDialogState extends State<_ResultDialog> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _year;
  late final TextEditingController _sem;
  late final TextEditingController _sgpa;
  late final TextEditingController _cgpa;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _year = TextEditingController(text: widget.existing?.academicYear ?? '');
    _sem = TextEditingController(
        text: widget.existing?.semester.toString() ?? '');
    _sgpa = TextEditingController(text: widget.existing?.sgpa?.toString() ?? '');
    _cgpa = TextEditingController(text: widget.existing?.cgpa?.toString() ?? '');
  }

  @override
  void dispose() {
    _year.dispose();
    _sem.dispose();
    _sgpa.dispose();
    _cgpa.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await recordsRepositoryProvider.upsertResult({
        'academicYear': _year.text.trim(),
        'semester': int.tryParse(_sem.text.trim()) ?? 1,
        'sgpa': double.tryParse(_sgpa.text.trim()),
        'cgpa': double.tryParse(_cgpa.text.trim()),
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
    final isEdit = widget.existing != null;
    return AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(isEdit ? 'Edit Result' : 'Record Result',
          style: const TextStyle(fontWeight: FontWeight.w800)),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _year,
              decoration: const InputDecoration(
                  labelText: 'Academic Year', hintText: 'e.g. 2026-2027'),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Academic year is required'
                  : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _sem,
              keyboardType: TextInputType.number,
              decoration:
                  const InputDecoration(labelText: 'Semester', hintText: '1'),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Semester is required'
                  : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _sgpa,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration:
                  const InputDecoration(labelText: 'SGPA', hintText: '8.50'),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _cgpa,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration:
                  const InputDecoration(labelText: 'CGPA', hintText: '8.50'),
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
              : Text(isEdit ? 'Save' : 'Record'),
        ),
      ],
    );
  }
}