import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/homework_models.dart';
import '../../data/homework_repository.dart';
import 'create_homework_page.dart';
import 'homework_detail_page.dart';

class HomeworkPage extends ConsumerStatefulWidget {
  final String? collegeId;
  final bool canCreate;
  final bool canGrade;
  final bool canSubmit;
  const HomeworkPage({
    super.key,
    this.collegeId,
    this.canCreate = false,
    this.canGrade = false,
    this.canSubmit = false,
  });

  @override
  ConsumerState<HomeworkPage> createState() => _HomeworkPageState();
}

const _assignedBlue = Color(0xFF1E6FD9);
const _submittedGreen = Color(0xFF2E7D32);

class _HomeworkPageState extends ConsumerState<HomeworkPage> {
  List<Homework> _items = [];
  HomeworkStats? _stats;
  bool _loading = true;
  String? _error;

  String _statusFilter = '';
  String? _subjectFilter;
  String _dueFilter = 'all';

  static const _teacherRoles = {
    'SUPER_ADMIN',
    'COLLEGE_ADMIN',
    'COLLEGE_FACULTY',
    'TEACHER',
  };
  static const _studentRoles = {'COLLEGE_STUDENT', 'STUDENT'};

  bool get _canCreate =>
      widget.canCreate || _teacherRoles.contains(ref.watch(authProvider).user?.role);
  bool get _canGrade =>
      widget.canGrade || _teacherRoles.contains(ref.watch(authProvider).user?.role);
  bool get _canSubmit =>
      widget.canSubmit || _studentRoles.contains(ref.watch(authProvider).user?.role);
  bool get _isStudent => _canSubmit && !_canCreate && !_canGrade;

  static const _studentFilters = [
    ('', 'All'),
    ('ASSIGNED', 'Assigned'),
    ('PENDING', 'Pending'),
    ('SUBMITTED', 'Submitted'),
    ('OVERDUE', 'Overdue'),
    ('EVALUATED', 'Evaluated'),
    ('RETURNED', 'Returned'),
  ];
  static const _adminFilters = [
    ('', 'All'),
    ('PUBLISHED', 'Published'),
    ('CLOSED', 'Closed'),
    ('ARCHIVED', 'Archived'),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool showSpinner = true}) async {
    if (showSpinner) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final items = await homeworkRepositoryProvider.list(
        overrideCollegeId: widget.collegeId,
        take: 100,
      );
      HomeworkStats? stats;
      if (!_isStudent) {
        try {
          stats = await homeworkRepositoryProvider
              .stats(overrideCollegeId: widget.collegeId);
        } catch (_) {}
      }
      if (mounted) {
        setState(() {
          _items = items;
          _stats = stats;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = '$e';
        });
      }
    }
  }

  Future<void> _openCreate() async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
          builder: (_) => CreateHomeworkPage(collegeId: widget.collegeId)),
    );
    if (created == true) _load(showSpinner: false);
  }

  // ── Derived data ───────────────────────────────────────────────────

  List<Homework> get _visible {
    var list = [..._items];
    if (_isStudent) {
      if (_statusFilter.isNotEmpty) {
        list = list.where((h) => (h.studentStatus ?? '') == _statusFilter).toList();
      }
      if (_subjectFilter != null && _subjectFilter!.isNotEmpty) {
        list = list.where((h) => h.subjectId == _subjectFilter).toList();
      }
      final now = DateTime.now();
      switch (_dueFilter) {
        case 'overdue':
          list = list.where((h) => h.isOverdue).toList();
          break;
        case 'week':
          list = list
              .where((h) {
                final d = DateTime.tryParse(h.dueDate);
                if (d == null) return false;
                final diff = d.difference(now);
                return diff.inDays >= 0 && diff.inDays <= 7;
              })
              .toList();
          break;
      }
      list.sort((a, b) {
        final da = DateTime.tryParse(a.dueDate);
        final db = DateTime.tryParse(b.dueDate);
        if (da == null || db == null) return 0;
        return da.compareTo(db);
      });
    } else if (_statusFilter.isNotEmpty) {
      list = list.where((h) => h.status == _statusFilter).toList();
    }
    return list;
  }

  Map<String, int> get _counts {
    final c = {
      'total': _items.length,
      'pending': 0,
      'submitted': 0,
      'overdue': 0,
      'evaluated': 0,
    };
    for (final h in _items) {
      switch (h.studentStatus) {
        case 'ASSIGNED':
        case 'PENDING':
          c['pending'] = (c['pending'] ?? 0) + 1;
          break;
        case 'SUBMITTED':
          c['submitted'] = (c['submitted'] ?? 0) + 1;
          break;
        case 'OVERDUE':
          c['overdue'] = (c['overdue'] ?? 0) + 1;
          break;
        case 'EVALUATED':
          c['evaluated'] = (c['evaluated'] ?? 0) + 1;
          break;
      }
    }
    return c;
  }

  List<(String, String)> get _subjectOptions {
    final map = <String, String>{};
    for (final h in _items) {
      final name = (h.subjectName ?? '').isNotEmpty
          ? h.subjectName!
          : (h.subjectCode ?? h.subjectId);
      map[h.subjectId] = name;
    }
    return map.entries.map((e) => (e.key, e.value)).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surfaceAlt,
      floatingActionButton: _canCreate
          ? SafeArea(
              top: false,
              bottom: true,
              child: FloatingActionButton.extended(
                onPressed: _openCreate,
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.textOnPrimary,
                icon: const Icon(Icons.add_rounded),
                label: const Text('New Homework',
                    style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            )
          : null,
      body: SafeArea(
        child: _loading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.primary))
            : _error != null
                ? _errorState()
                : RefreshIndicator(
                    onRefresh: () => _load(showSpinner: false),
                    color: AppColors.primary,
                    child: _isStudent ? _studentBody() : _adminBody(),
                  ),
      ),
    );
  }

  Widget _studentBody() {
    final c = _counts;
    final visible = _visible;
    return ListView(
      padding: EdgeInsets.fromLTRB(
        16, 14, 16, 16 + MediaQuery.of(context).padding.bottom,
      ),
      children: [
        _hero(c['total'] ?? 0),
        const SizedBox(height: 16),
        _overviewGrid(c),
        const SizedBox(height: 16),
        _subjectFilterBar(),
        const SizedBox(height: 10),
        _statusChips(),
        const SizedBox(height: 10),
        _dueChips(),
        const SizedBox(height: 14),
        if (visible.isEmpty)
          _emptyState()
        else
          ...visible.map((h) => _studentCard(h)),
      ],
    );
  }

  Widget _adminBody() {
    return CustomScrollView(
      slivers: [
        SliverAppBar(
          pinned: true,
          elevation: 0,
          scrolledUnderElevation: 0,
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.textOnPrimary,
          title: const Text('Homework',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        ),
        if (_stats != null) SliverToBoxAdapter(child: _statsStrip(_stats!)),
        SliverToBoxAdapter(child: _adminFilterBar()),
        if (_visible.isEmpty)
          SliverFillRemaining(hasScrollBody: false, child: _emptyState())
        else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                16, 4, 16, 16 + MediaQuery.of(context).padding.bottom,
              ),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (ctx, i) => _adminCard(_visible[i]),
                childCount: _visible.length,
              ),
            ),
          ),
      ],
    );
  }

  // ── Student widgets ────────────────────────────────────────────────

  Widget _hero(int total) => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppColors.primary, AppColors.primary, AppColors.primaryLight],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withOpacity(0.28),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            if (Navigator.canPop(context)) ...[
              InkWell(
                onTap: () => Navigator.maybePop(context),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.16),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.arrow_back_rounded,
                      color: Colors.white, size: 22),
                ),
              ),
              const SizedBox(width: 12),
            ] else
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.16),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(Icons.assignment_rounded,
                    color: Colors.white, size: 26),
              ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('My Homework',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w900)),
                  const SizedBox(height: 3),
                  Text('$total assignment${total == 1 ? '' : 's'}',
                      style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _overviewGrid(Map<String, int> c) {
    final items = [
      ('Total', c['total'] ?? 0, AppColors.primary, Icons.assignment_rounded),
      ('Pending', c['pending'] ?? 0, AppColors.warning, Icons.schedule_rounded),
      ('Submitted', c['submitted'] ?? 0, _submittedGreen, Icons.upload_rounded),
      ('Overdue', c['overdue'] ?? 0, AppColors.danger, Icons.error_rounded),
      ('Evaluated', c['evaluated'] ?? 0, AppColors.purple, Icons.grade_rounded),
    ];
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: items
          .map((e) => SizedBox(
                width: (MediaQuery.of(context).size.width - 40 - 20) /
                    (MediaQuery.of(context).size.width < 600 ? 2 : 5),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(e.$4, color: e.$3, size: 20),
                      const SizedBox(height: 6),
                      Text('${e.$2}',
                          style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              color: e.$3)),
                      const SizedBox(height: 1),
                      Text(e.$1,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textMuted)),
                    ],
                  ),
                ),
              ))
          .toList(),
    );
  }

  Widget _subjectFilterBar() {
    final opts = _subjectOptions;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: DropdownButtonFormField<String>(
        value: _subjectFilter,
        isExpanded: true,
        decoration: const InputDecoration(
          border: InputBorder.none,
          prefixIcon: Icon(Icons.menu_book_rounded,
              size: 18, color: AppColors.accent),
          hintText: 'All subjects',
        ),
        items: [
          const DropdownMenuItem(value: null, child: Text('All subjects')),
          ...opts.map((o) => DropdownMenuItem(
                value: o.$1,
                child: Text(o.$2,
                    maxLines: 1, overflow: TextOverflow.ellipsis),
              )),
        ],
        onChanged: (v) => setState(() => _subjectFilter = v),
      ),
    );
  }

  Widget _statusChips() {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _studentFilters.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (ctx, i) {
          final f = _studentFilters[i];
          final active = _statusFilter == f.$1;
          return InkWell(
            onTap: () => setState(() => _statusFilter = f.$1),
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: active ? AppColors.primary : AppColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                    color: active ? AppColors.primary : AppColors.border),
              ),
              child: Text(f.$2,
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: active
                          ? AppColors.textOnPrimary
                          : AppColors.textPrimary)),
            ),
          );
        },
      ),
    );
  }

  Widget _dueChips() {
    final opts = [
      ('all', 'Any due date'),
      ('week', 'Next 7 days'),
      ('overdue', 'Overdue'),
    ];
    return Row(
      children: opts
          .map((o) => Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(o.$2,
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _dueFilter == o.$1
                              ? AppColors.textOnPrimary
                              : AppColors.textPrimary)),
                  selected: _dueFilter == o.$1,
                  selectedColor: AppColors.accent,
                  backgroundColor: AppColors.surface,
                  side: BorderSide(color: AppColors.border),
                  onSelected: (_) => setState(() => _dueFilter = o.$1),
                ),
              ))
          .toList(),
    );
  }

  Widget _studentCard(Homework h) {
    final status = h.studentStatus ?? 'PENDING';
    final color = _statusColor(status);
    final due = DateTime.tryParse(h.dueDate);
    final overdue = status == 'OVERDUE';
    return InkWell(
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => HomeworkDetailPage(
                  homeworkId: h.id,
                  collegeId: widget.collegeId,
                  canGrade: _canGrade,
                  canSubmit: _canSubmit)),
        );
        _load(showSpinner: false);
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: overdue ? AppColors.danger.withOpacity(0.5) : AppColors.border,
              width: overdue ? 1.4 : 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _statusBadge(status, color),
                const Spacer(),
                if (h.attachmentUrls.isNotEmpty)
                  const Icon(Icons.attach_file_rounded,
                      size: 15, color: AppColors.textMuted),
              ],
            ),
            const SizedBox(height: 8),
            Text(h.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary)),
            const SizedBox(height: 4),
            Row(
              children: [
                if ((h.subjectName ?? '').isNotEmpty) ...[
                  Flexible(
                    child: Text(
                        [
                          h.subjectName!,
                          if ((h.subjectCode ?? '').isNotEmpty) '(${h.subjectCode})',
                        ].join(' '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.accent)),
                  ),
                  const SizedBox(width: 8),
                ],
                if ((h.teacherName ?? '').isNotEmpty)
                  Flexible(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.person_rounded,
                            size: 13, color: AppColors.textMuted),
                        const SizedBox(width: 3),
                        Flexible(
                          child: Text(h.teacherName!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.textMuted)),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(overdue ? Icons.error_rounded : Icons.event_rounded,
                    size: 14,
                    color: overdue ? AppColors.danger : AppColors.textMuted),
                const SizedBox(width: 4),
                Text(
                    due == null
                        ? 'Due ${h.dueDate}'
                        : 'Due ${_fmt(due)}${overdue ? ' · Overdue' : ''}',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: overdue ? AppColors.danger : AppColors.textPrimary)),
              ],
            ),
            if (h.isEvaluated && h.mySubmission != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.purple.withOpacity(0.07),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.grade_rounded,
                        size: 16, color: AppColors.purple),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        [
                          if ((h.mySubmission!.grade ?? '').isNotEmpty)
                            'Grade: ${h.mySubmission!.grade}',
                          if ((h.mySubmission!.feedback ?? '').isNotEmpty)
                            h.mySubmission!.feedback!,
                        ].join(' · '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ── Admin widgets (unchanged behaviour) ────────────────────────────

  Widget _statsStrip(HomeworkStats s) {
    final items = [
      ('Total', s.total, AppColors.accent),
      ('Published', s.published, AppColors.success),
      ('Submissions', s.submissions, AppColors.primary),
      ('To Grade', s.pendingGrading, AppColors.warning),
    ];
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: items
            .map((e) => Expanded(
                  child: Column(
                    children: [
                      Text(e.$2.toString(),
                          style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              color: e.$3)),
                      const SizedBox(height: 4),
                      Text(e.$1,
                          style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textMuted)),
                    ],
                  ),
                ))
            .toList(),
      ),
    );
  }

  Widget _adminFilterBar() {
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: _adminFilters.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (ctx, i) {
          final f = _adminFilters[i];
          final active = _statusFilter == f.$1;
          return InkWell(
            onTap: () {
              setState(() => _statusFilter = f.$1);
              _load(showSpinner: false);
            },
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: active ? AppColors.primary : AppColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                    color: active ? AppColors.primary : AppColors.border),
              ),
              child: Text(f.$2,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: active
                          ? AppColors.textOnPrimary
                          : AppColors.textPrimary)),
            ),
          );
        },
      ),
    );
  }

  Widget _adminCard(Homework h) {
    return InkWell(
      onTap: () async {
        await Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => HomeworkDetailPage(
                  homeworkId: h.id,
                  collegeId: widget.collegeId,
                  canGrade: _canGrade,
                  canSubmit: _canSubmit)),
        );
        _load(showSpinner: false);
      },
      borderRadius: BorderRadius.circular(14),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: _adminStatusColor(h.status).withOpacity(0.14),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(h.status,
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: _adminStatusColor(h.status))),
            ),
            const SizedBox(height: 10),
            Text(h.title,
                style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary)),
            const SizedBox(height: 4),
            if ((h.subjectName ?? '').isNotEmpty)
              Text(h.subjectName!,
                  style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.accent)),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.event_rounded,
                    size: 14, color: AppColors.textMuted),
                const SizedBox(width: 4),
                Text('Due ${_fmtDate(h.dueDate)}',
                    style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── Shared ─────────────────────────────────────────────────────────

  Widget _emptyState() => Center(
        child: Padding(
          padding: const EdgeInsets.only(top: 40, left: 24, right: 24),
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
                child: const Icon(Icons.assignment_rounded,
                    color: AppColors.primary, size: 34),
              ),
              const SizedBox(height: 16),
              const Text('No homework',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary)),
              const SizedBox(height: 6),
              const Text('Assignments will appear here.',
                  style: TextStyle(fontSize: 13, color: AppColors.textMuted)),
            ],
          ),
        ),
      );

  Widget _errorState() => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_rounded,
                  size: 46, color: AppColors.danger),
              const SizedBox(height: 14),
              const Text('Could not load homework',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary)),
              const SizedBox(height: 6),
              Text(_error ?? '',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textMuted)),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: () => _load(),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Retry',
                    style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
      );

  Color _statusColor(String s) {
    switch (s) {
      case 'ASSIGNED':
        return _assignedBlue;
      case 'PENDING':
        return AppColors.warning;
      case 'SUBMITTED':
        return _submittedGreen;
      case 'OVERDUE':
        return AppColors.danger;
      case 'EVALUATED':
        return AppColors.purple;
      case 'RETURNED':
        return AppColors.primary;
      default:
        return AppColors.textMuted;
    }
  }

  Color _adminStatusColor(String s) {
    switch (s) {
      case 'PUBLISHED':
        return AppColors.success;
      case 'CLOSED':
        return AppColors.warning;
      case 'ARCHIVED':
        return AppColors.textMuted;
      case 'DRAFT':
        return AppColors.accent;
      default:
        return AppColors.textMuted;
    }
  }

  Widget _statusBadge(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w900,
                color: color,
                letterSpacing: 0.3)),
      );

  String _fmt(DateTime d) {
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final hh = d.hour.toString().padLeft(2, '0');
    final mm = d.minute.toString().padLeft(2, '0');
    return '${d.day} ${m[d.month - 1]} · $hh:$mm';
  }

  String _fmtDate(String iso) {
    final d = DateTime.tryParse(iso);
    if (d == null) return iso;
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${d.day} ${m[d.month - 1]} ${d.year}';
  }
}
