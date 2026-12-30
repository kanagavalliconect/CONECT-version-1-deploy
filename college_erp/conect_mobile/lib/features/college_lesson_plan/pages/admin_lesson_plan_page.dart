import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../auth/presentation/providers/auth_provider.dart';
import '../models/lesson_plan_model.dart';
import '../providers/lesson_plan_provider.dart';

Text _t(String v, double size,
        [Color c = AppColors.textPrimary,
        FontWeight w = FontWeight.w600,
        int lines = 1]) =>
    Text(v,
        maxLines: lines,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: size, color: c, fontWeight: w, height: 1.25));

Color _tint(Color c, [double o = 0.1]) =>
    Color.alphaBlend(c.withOpacity(o), AppColors.surface);

BoxDecoration _cardDeco() => BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      boxShadow: [
        BoxShadow(
            color: AppColors.primary.withOpacity(.10),
            blurRadius: 12,
            offset: const Offset(0, 4)),
      ],
    );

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

List<LessonPlanModel> _dedupe(List<LessonPlanModel> items) {
  final seen = <String>{};
  return items.where((p) => seen.add(p.id)).toList();
}

class AdminLessonPlanPage extends ConsumerWidget {
  const AdminLessonPlanPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: Column(children: [
            const _Header(),
            Expanded(
              child: SafeArea(
                top: false,
                bottom: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 600),
                    child: _PlanList(
                        collegeId: user?.collegeId ?? '',
                        role: user?.role ?? ''),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    return ClipPath(
      clipper: _WaveClipper(),
      child: Container(
        decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
        padding: EdgeInsets.fromLTRB(
            4, MediaQuery.of(context).padding.top + 8, 12, 24),
        child: Row(children: [
          if (Navigator.canPop(context))
            IconButton(
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
              onPressed: () => Navigator.maybePop(context),
            )
          else
            const SizedBox(width: 12),
          const Icon(Icons.auto_stories_rounded, size: 32, color: Colors.white),
          const SizedBox(width: 10),
          Container(width: 1, height: 34, color: Colors.white38),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _t('Lesson Plans', 18, Colors.white, FontWeight.w800),
                _t('Review and track teaching plans', 12, Colors.white),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

class _Stats extends ConsumerWidget {
  const _Stats();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(lessonPlanStatsProvider).when(
          data: (s) => Column(children: [
            _line([
              ('Total', '${s.total}', AppColors.primary, Icons.layers_rounded),
              ('Drafts', '${s.drafts}', AppColors.textMuted,
                  Icons.edit_note_rounded),
              ('Submitted', '${s.submittedForApproval}', AppColors.warning,
                  Icons.upload_rounded),
            ]),
            const SizedBox(height: 8),
            _line([
              ('Approved', '${s.approved}', AppColors.success,
                  Icons.verified_rounded),
              ('Rejected', '${s.rejected}', AppColors.danger,
                  Icons.cancel_rounded),
              ('Overdue', '${s.overdue}', AppColors.orange,
                  Icons.schedule_rounded),
            ]),
          ]),
          loading: () => const SizedBox(
              height: 80, child: Center(child: CircularProgressIndicator())),
          error: (_, __) => const SizedBox.shrink(),
        );
  }

  Widget _line(List<(String, String, Color, IconData)> items) => Row(children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
              decoration: BoxDecoration(
                color: _tint(items[i].$3, .08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: items[i].$3.withOpacity(.18)),
              ),
              child: Column(children: [
                Icon(items[i].$4, color: items[i].$3, size: 20),
                const SizedBox(height: 4),
                _t(items[i].$2, 18, items[i].$3, FontWeight.w900),
                _t(items[i].$1, 10.5, AppColors.textPrimary, FontWeight.w700),
              ]),
            ),
          ),
        ],
      ]);
}

class _PlanList extends ConsumerStatefulWidget {
  final String collegeId;
  final String role;
  const _PlanList({required this.collegeId, required this.role});

  @override
  ConsumerState<_PlanList> createState() => _PlanListState();
}

class _PlanListState extends ConsumerState<_PlanList> {
  String? _statusFilter;
  String _search = '';
  final _searchCtrl = TextEditingController();

  static const List<(String?, String)> _filters = [
    (null, 'All'),
    ('DRAFT', 'Draft'),
    ('SUBMITTED', 'Submitted'),
    ('UNDER_REVIEW', 'Under Review'),
    ('APPROVED', 'Approved'),
    ('REVISION_REQUESTED', 'Revision Requested'),
    ('REJECTED', 'Rejected'),
  ];

  bool get _isAdmin =>
      widget.role == 'COLLEGE_ADMIN' || widget.role == 'SUPER_ADMIN';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _apply(take: 20);
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _apply({int? take}) {
    final notifier = ref.read(lessonPlanListProvider(widget.role).notifier);
    final search = _search.isEmpty ? null : _search;
    if (take == null) {
      notifier.setFilters(
          collegeId: widget.collegeId,
          search: search,
          approvalStatus: _statusFilter,
          page: 1);
    } else {
      notifier.setFilters(
          collegeId: widget.collegeId,
          search: search,
          approvalStatus: _statusFilter,
          page: 1,
          take: take);
    }
  }

  Future<void> _refresh() async {
    ref.invalidate(lessonPlanStatsProvider);
    await ref.read(lessonPlanListProvider(widget.role).notifier).refresh();
  }

  Future<void> _delete(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Lesson Plan'),
        content: const Text('This action cannot be undone. Are you sure?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: AppColors.textWhite,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(lessonPlanRepositoryProvider).delete(id: id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Lesson plan deleted')),
        );
        _refresh();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Delete failed: $e'), backgroundColor: AppColors.danger),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(lessonPlanListProvider(widget.role));

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(
            12, 10, 12, 24 + MediaQuery.of(context).padding.bottom),
        children: [
          const _Stats(),
          const SizedBox(height: 14),
          _searchBar(),
          const SizedBox(height: 10),
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _filters.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final f = _filters[i];
                final active = _statusFilter == f.$1;
                return Material(
                  color: active
                      ? AppColors.primary
                      : _tint(AppColors.primary, .10),
                  shape: const StadiumBorder(),
                  child: InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: () {
                      setState(() => _statusFilter = f.$1);
                      _apply();
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 9),
                      child: _t(
                          f.$2,
                          12.5,
                          active
                              ? AppColors.textOnPrimary
                              : AppColors.textPrimary,
                          FontWeight.w700),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerLeft,
            child: ClipPath(
              clipper: _TabClipper(),
              child: Container(
                width: 200,
                height: 36,
                padding: const EdgeInsets.only(left: 14),
                decoration:
                    const BoxDecoration(gradient: AppColors.primaryGradient),
                child: Row(children: [
                  const Icon(Icons.checklist_rounded,
                      size: 18, color: Colors.white),
                  const SizedBox(width: 8),
                  _t('Plans (${state.items.length})', 14, Colors.white,
                      FontWeight.w800),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (state.isLoading && _dedupe(state.items).isEmpty)
            const Padding(
              padding: EdgeInsets.all(40),
              child: Center(
                  child: CircularProgressIndicator(color: AppColors.primary)),
            )
          else if (state.error != null && _dedupe(state.items).isEmpty)
            _message(Icons.cloud_off_rounded, AppColors.danger,
                'Could not load lesson plans', '${state.error}',
                retry: true)
          else if (_dedupe(state.items).isEmpty)
            _message(Icons.auto_stories_rounded, AppColors.primary,
                'No lesson plans', 'Try another search or status.')
          else
            ..._dedupe(state.items).map(_card),
        ],
      ),
    );
  }

  Widget _searchBar() => Container(
        decoration: _cardDeco(),
        child: ValueListenableBuilder<TextEditingValue>(
          valueListenable: _searchCtrl,
          builder: (_, value, __) => TextField(
            controller: _searchCtrl,
            textInputAction: TextInputAction.search,
            style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
            decoration: InputDecoration(
              hintText: 'Search topic, subject, staff',
              hintStyle:
                  const TextStyle(fontSize: 13, color: AppColors.textMuted),
              prefixIcon: const Icon(Icons.search_rounded,
                  size: 20, color: AppColors.primary),
              suffixIcon: value.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        _searchCtrl.clear();
                        _search = '';
                        _apply();
                      },
                    ),
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onSubmitted: (v) {
              _search = v.trim();
              _apply();
            },
          ),
        ),
      );

  Widget _info(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(top: 5),
        child: Row(children: [
          Icon(icon, size: 14, color: AppColors.textMuted),
          const SizedBox(width: 6),
          Expanded(child: _t(text, 12, AppColors.textMuted)),
        ]),
      );

  Widget _pill(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
            color: _tint(color, .14), borderRadius: BorderRadius.circular(20)),
        child: _t(text, 11, color, FontWeight.w800),
      );

  Widget _card(LessonPlanModel plan) {
    final status = plan.approvalStatus;
    final color = _statusColor(status);
    final canReview = _isAdmin &&
        (status == LessonPlanApprovalStatus.submitted ||
            status == LessonPlanApprovalStatus.underReview ||
            status == LessonPlanApprovalStatus.revisionRequested);
    final dates =
        '${DateFormat('MMM d').format(plan.plannedStartDate)} - ${DateFormat('MMM d, yyyy').format(plan.plannedEndDate)}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: _cardDeco(),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => context.push(
                '/college/${plan.collegeId}/lesson-plans/${plan.id}/detail'),
            child: Container(
              decoration: BoxDecoration(
                  border: Border(left: BorderSide(color: color, width: 5))),
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Flexible(child: _pill(_label(status.value), color)),
                    const Spacer(),
                    if (plan.attachments.isNotEmpty)
                      const Icon(Icons.attach_file_rounded,
                          size: 16, color: AppColors.textMuted),
                    IconButton(
                      icon: const Icon(Icons.delete_rounded,
                          size: 18, color: AppColors.danger),
                      tooltip: 'Delete',
                      onPressed: () => _delete(plan.id),
                      constraints: const BoxConstraints(),
                      visualDensity: VisualDensity.compact,
                    ),
                  ]),
                  const SizedBox(height: 8),
                  _t(plan.topic, 15, AppColors.textPrimary, FontWeight.w800, 2),
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    _pill(plan.subject?.name ?? '-', AppColors.primary),
                    _pill(plan.batchDivision ?? '-', AppColors.success),
                  ]),
                  const SizedBox(height: 4),
                  _info(Icons.person_rounded, plan.staff?.name ?? '-'),
                  _info(Icons.event_rounded, dates),
                  _info(Icons.assignment_rounded,
                      _label(plan.executionStatus.value)),
                  if (canReview) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => _review(plan),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.textWhite,
                          shape: const StadiumBorder(),
                        ),
                        icon: const Icon(Icons.fact_check_rounded, size: 18),
                        label: const Text('Review'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _message(IconData icon, Color color, String title, String text,
          {bool retry = false}) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 32, 24, 0),
        child: Column(children: [
          CircleAvatar(
            radius: 36,
            backgroundColor: _tint(color),
            child: Icon(icon, color: color, size: 36),
          ),
          const SizedBox(height: 16),
          _t(title, 16, color, FontWeight.w800, 2),
          const SizedBox(height: 4),
          _t(text, 13, AppColors.textMuted, FontWeight.w500, 4),
          if (retry)
            TextButton(onPressed: _refresh, child: const Text('Retry')),
        ]),
      );

  Future<void> _review(LessonPlanModel plan) async {
    String status = 'APPROVED';
    String remarks = '';
    InputDecoration field(String label) => InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        );
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        insetPadding: const EdgeInsets.all(16),
        title: _t('Review Lesson Plan', 17, AppColors.textPrimary,
            FontWeight.w800),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _t(plan.topic, 14, AppColors.textPrimary, FontWeight.w700, 3),
                _info(Icons.person_rounded, plan.staff?.name ?? '-'),
                _info(Icons.menu_book_rounded, plan.subject?.name ?? '-'),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: status,
                  isExpanded: true,
                  items: const [
                    DropdownMenuItem(
                        value: 'APPROVED', child: Text('Approve & Publish')),
                    DropdownMenuItem(value: 'REJECTED', child: Text('Reject')),
                    DropdownMenuItem(
                        value: 'REVISION_REQUESTED',
                        child: Text('Request Correction')),
                  ],
                  onChanged: (v) => status = v!,
                  decoration: field('Decision'),
                ),
                const SizedBox(height: 12),
                TextField(
                  maxLines: 3,
                  decoration: field('Remarks (optional)'),
                  onChanged: (v) => remarks = v,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(
                dialogCtx, {'status': status, 'remarks': remarks}),
            style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.textWhite),
            child: const Text('Submit Decision'),
          ),
        ],
      ),
    );
    if (result == null || !mounted) return;
    try {
      await ref.read(lessonPlanRepositoryProvider).review(
            id: plan.id,
            payload: ApproveLessonPlanPayload(
                status: result['status'], remarks: result['remarks']),
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Lesson plan ${_label(result['status'])}')));
      await _refresh();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Failed: $e'), backgroundColor: AppColors.danger));
      }
    }
  }
}

class _WaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..lineTo(0, s.height - 8)
    ..quadraticBezierTo(s.width * .45, s.height + 4, s.width * .75, s.height - 3)
    ..quadraticBezierTo(s.width * .9, s.height - 7, s.width, s.height - 18)
    ..lineTo(s.width, 0)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _TabClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..lineTo(s.width, 0)
    ..quadraticBezierTo(s.width - 14, s.height, s.width - 40, s.height)
    ..lineTo(0, s.height)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}