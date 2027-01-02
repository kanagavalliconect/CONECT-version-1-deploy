import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../auth/presentation/providers/auth_provider.dart';
import '../models/lesson_plan_model.dart';
import '../providers/lesson_plan_provider.dart';

String _label(String v) => v
    .split('_')
    .map((w) =>
        w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}')
    .join(' ');

Color _statusColor(LessonPlanApprovalStatus s) {
  switch (s) {
    case LessonPlanApprovalStatus.approved:
      return AppColors.success;
    case LessonPlanApprovalStatus.rejected:
      return AppColors.danger;
    case LessonPlanApprovalStatus.submitted:
      return AppColors.warning;
    case LessonPlanApprovalStatus.underReview:
      return AppColors.accent;
    case LessonPlanApprovalStatus.revisionRequested:
      return AppColors.orange;
    case LessonPlanApprovalStatus.draft:
      return AppColors.textMuted;
  }
}

class FacultyLessonPlanPage extends ConsumerStatefulWidget {
  const FacultyLessonPlanPage({super.key});

  @override
  ConsumerState<FacultyLessonPlanPage> createState() =>
      _FacultyLessonPlanPageState();
}

class _FacultyLessonPlanPageState extends ConsumerState<FacultyLessonPlanPage> {
  final _searchCtrl = TextEditingController();

  String get _collegeId => ref.read(authProvider).user?.collegeId ?? '';
  String get _role => ref.read(authProvider).user?.role ?? '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(lessonPlanListProvider(_role).notifier).setFilters(
          collegeId: _collegeId, search: null, page: 1, take: 20);
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    await ref.read(lessonPlanListProvider(_role).notifier).refresh();
  }

  void _search(String v) {
    ref.read(lessonPlanListProvider(_role).notifier).setFilters(
        collegeId: _collegeId,
        search: v.trim().isEmpty ? null : v.trim(),
        page: 1);
  }

  // Opens create/edit/detail, then refreshes on return.
  Future<void> _open(String path) async {
    await context.push(path);
    if (mounted) await _refresh();
  }

  void _toast(String text, {bool error = false}) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(text),
          backgroundColor: error ? AppColors.danger : null));

  @override
  Widget build(BuildContext context) {
    ref.watch(authProvider);
    final state = ref.watch(lessonPlanListProvider(_role));
    final seen = <String>{};
    final items = state.items.where((p) => seen.add(p.id)).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('My Lesson Plans',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textWhite,
        elevation: 0,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open('/college/$_collegeId/lesson-plans/create'),
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textWhite,
        icon: const Icon(Icons.add_rounded, size: 20),
        label: const Text('New Plan',
            style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                child: TextField(
                  controller: _searchCtrl,
                  textInputAction: TextInputAction.search,
                  onSubmitted: _search,
                  decoration: InputDecoration(
                    hintText: 'Search topic or subject',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    suffixIcon: IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        _searchCtrl.clear();
                        _search('');
                      },
                    ),
                    filled: true,
                    fillColor: AppColors.surface,
                    isDense: true,
                    enabledBorder: _border(AppColors.border),
                    focusedBorder: _border(AppColors.primary),
                  ),
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: _refresh,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: EdgeInsets.fromLTRB(12, 4, 12,
                        88 + MediaQuery.of(context).padding.bottom),
                    children: [
                      if (items.isEmpty && state.isLoading)
                        const Padding(
                          padding: EdgeInsets.all(48),
                          child: Center(
                              child: CircularProgressIndicator(
                                  color: AppColors.primary)),
                        )
                      else if (items.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(48),
                          child: Text(
                            state.error != null
                                ? 'Error: ${state.error}\nPull down to retry.'
                                : 'No lesson plans yet',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: state.error != null
                                    ? AppColors.danger
                                    : AppColors.textMuted),
                          ),
                        )
                      else
                        ...items.map(_card),
                    ],
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  OutlineInputBorder _border(Color c) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: c));

  Widget _meta(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 15, color: AppColors.textMuted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                style: const TextStyle(
                    fontSize: 12.5, color: AppColors.textMuted)),
          ),
        ]),
      );

  Widget _card(LessonPlanModel plan) {
    final status = plan.approvalStatus;
    final color = _statusColor(status);
    final isDraft = status == LessonPlanApprovalStatus.draft;
    final canEdit = isDraft ||
        status == LessonPlanApprovalStatus.revisionRequested ||
        status == LessonPlanApprovalStatus.rejected;
    final canProgress = status == LessonPlanApprovalStatus.approved;
    final base = '/college/${plan.collegeId}/lesson-plans/${plan.id}';
    final classLine = [plan.batchDivision, plan.semester?.name]
        .whereType<String>()
        .where((v) => v.isNotEmpty)
        .join(' · ');

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
              color: AppColors.primary.withOpacity(.06),
              blurRadius: 16,
              offset: const Offset(0, 6)),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _open('$base/detail'),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Text(plan.subject?.name ?? '-',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary)),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                      color: color.withOpacity(.12),
                      borderRadius: BorderRadius.circular(20)),
                  child: Text(_label(status.value),
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: color)),
                ),
              ]),
              const SizedBox(height: 8),
              Text(plan.topic,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 15.5,
                      height: 1.3,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary)),
              if (classLine.isNotEmpty) _meta(Icons.groups_rounded, classLine),
              _meta(Icons.event_rounded,
                  '${DateFormat('MMM d').format(plan.plannedStartDate)} - ${DateFormat('MMM d, yyyy').format(plan.plannedEndDate)}'),
              _meta(Icons.timelapse_rounded,
                  _label(plan.executionStatus.value)),
              if (canEdit || canProgress) ...[
                const Divider(height: 24),
                Row(children: [
                  if (isDraft)
                    IconButton(
                      tooltip: 'Delete',
                      icon: const Icon(Icons.delete_outline_rounded,
                          color: AppColors.danger),
                      onPressed: () => _delete(plan),
                    ),
                  const Spacer(),
                  if (canEdit)
                    OutlinedButton(
                      onPressed: () => _open('$base/edit'),
                      style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          shape: const StadiumBorder()),
                      child: const Text('Edit'),
                    ),
                  if (isDraft) ...[
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () => _submit(plan),
                      style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.textWhite,
                          shape: const StadiumBorder()),
                      child: const Text('Submit'),
                    ),
                  ],
                  if (canProgress)
                    FilledButton.icon(
                      onPressed: () => _progress(plan),
                      style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.textWhite,
                          shape: const StadiumBorder()),
                      icon: const Icon(Icons.trending_up_rounded, size: 18),
                      label: const Text('Update Progress'),
                    ),
                ]),
              ],
            ]),
          ),
        ),
      ),
    );
  }

  Future<void> _submit(LessonPlanModel plan) async {
    try {
      await ref.read(lessonPlanRepositoryProvider).submit(id: plan.id);
      if (!mounted) return;
      _toast('Submitted for approval');
      await _refresh();
    } catch (e) {
      if (mounted) _toast('Failed: $e', error: true);
    }
  }

  Future<void> _delete(LessonPlanModel plan) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Lesson Plan'),
        content: const Text('This action cannot be undone. Are you sure?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
                backgroundColor: AppColors.danger,
                foregroundColor: AppColors.textWhite),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await ref.read(lessonPlanRepositoryProvider).delete(id: plan.id);
      if (!mounted) return;
      _toast('Lesson plan deleted');
      await _refresh();
    } catch (e) {
      if (mounted) _toast('Delete failed: $e', error: true);
    }
  }

  Future<void> _progress(LessonPlanModel plan) async {
    String status = 'IN_PROGRESS';
    String notes = '';
    String understanding = '';
    String difficulties = '';
    String? completionDate;

    Widget field(String label, ValueChanged<String> onChanged,
            {int lines = 2}) =>
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: TextField(
            maxLines: lines,
            onChanged: onChanged,
            decoration: InputDecoration(
              labelText: label,
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        );

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialog) => AlertDialog(
          insetPadding: const EdgeInsets.all(16),
          title: const Text('Update Progress'),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                DropdownButtonFormField<String>(
                  value: status,
                  isExpanded: true,
                  items: const [
                    DropdownMenuItem(
                        value: 'IN_PROGRESS', child: Text('In Progress')),
                    DropdownMenuItem(
                        value: 'COMPLETED', child: Text('Completed')),
                  ],
                  onChanged: (v) => setDialog(() => status = v!),
                  decoration:
                      const InputDecoration(labelText: 'Execution Status'),
                ),
                field('Teaching Notes', (v) => notes = v),
                field('Student Understanding', (v) => understanding = v),
                field('Learning Difficulties', (v) => difficulties = v),
                if (status == 'COMPLETED')
                  field('Completion Date (YYYY-MM-DD)',
                      (v) => completionDate = v,
                      lines: 1),
              ]),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: const Text('Cancel')),
            FilledButton(
              onPressed: () => Navigator.pop(dialogCtx, {
                'status': status,
                'notes': notes,
                'understanding': understanding,
                'difficulties': difficulties,
                'completionDate':
                    status == 'COMPLETED' ? completionDate : null,
              }),
              style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.textWhite),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (result == null || !mounted) return;
    try {
      await ref.read(lessonPlanRepositoryProvider).updateProgress(
            id: plan.id,
            payload: LessonPlanProgressPayload(
              status: result['status'],
              teachingNotes: result['notes'],
              studentUnderstanding: result['understanding'],
              learningDifficulties: result['difficulties'],
              actualCompletionDate: result['completionDate'],
            ),
          );
      if (!mounted) return;
      _toast('Progress updated');
      await _refresh();
    } catch (e) {
      if (mounted) _toast('Failed: $e', error: true);
    }
  }
}