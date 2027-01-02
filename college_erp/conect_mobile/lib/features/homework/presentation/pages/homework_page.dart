import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

  // ═════════════════════════ UI ═════════════════════════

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

  @override
  Widget build(BuildContext context) {
    final student = _isStudent;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: Scaffold(
          backgroundColor: AppColors.background,
          floatingActionButton: _canCreate
              ? FloatingActionButton.extended(
                  onPressed: _openCreate,
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.textOnPrimary,
                  shape: const StadiumBorder(),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('New Homework',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                )
              : null,
          body: Column(children: [
            _header(student),
            Expanded(
              child: _loading
                  ? const Center(
                      child:
                          CircularProgressIndicator(color: AppColors.primary))
                  : _error != null
                      ? _errorState()
                      : RefreshIndicator(
                          onRefresh: () => _load(showSpinner: false),
                          color: AppColors.primary,
                          child: Center(
                            child: ConstrainedBox(
                              constraints:
                                  const BoxConstraints(maxWidth: 600),
                              child: student ? _studentBody() : _adminBody(),
                            ),
                          ),
                        ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _header(bool student) {
    final total = _items.length;
    return ClipPath(
      clipper: _WaveClipper(),
      child: Container(
        decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
        padding: EdgeInsets.fromLTRB(
            4, MediaQuery.of(context).padding.top + 8, 12, 24),
        child: Row(children: [
          if (Navigator.canPop(context))
            IconButton(
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
              onPressed: () => Navigator.maybePop(context),
            )
          else
            const SizedBox(width: 12),
          const Icon(Icons.assignment_rounded, size: 32, color: Colors.white),
          const SizedBox(width: 10),
          Container(width: 1, height: 34, color: Colors.white38),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _t(student ? 'My Homework' : 'Homework', 18, Colors.white,
                    FontWeight.w800),
                _t('$total assignment${total == 1 ? '' : 's'}', 12,
                    Colors.white),
              ],
            ),
          ),
        ]),
      ),
    );
  }

  Widget _tab(String title, IconData icon) => Align(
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
              Icon(icon, size: 18, color: Colors.white),
              const SizedBox(width: 8),
              _t(title, 14, Colors.white, FontWeight.w800),
            ]),
          ),
        ),
      );

  BoxDecoration _cardDeco({Color? border}) => BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: border == null ? null : Border.all(color: border, width: 1.4),
        boxShadow: [
          BoxShadow(
              color: AppColors.primary.withOpacity(.10),
              blurRadius: 12,
              offset: const Offset(0, 4)),
        ],
      );

  Widget _pill(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
            color: _tint(color, .14), borderRadius: BorderRadius.circular(20)),
        child: _t(label, 10.5, color, FontWeight.w900),
      );

  Widget _filterPill(String label, bool active, VoidCallback onTap) =>
      Material(
        color: active ? AppColors.primary : _tint(AppColors.primary, .10),
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            child: _t(label, 12.5,
                active ? AppColors.textOnPrimary : AppColors.textPrimary,
                FontWeight.w700),
          ),
        ),
      );

  // ── Student ────────────────────────────────────────────────────────

  Widget _studentBody() {
    final c = _counts;
    final visible = _visible;
    return ListView(
      padding: EdgeInsets.fromLTRB(
          12, 10, 12, 96 + MediaQuery.of(context).padding.bottom),
      children: [
        _progressBanner(c),
        const SizedBox(height: 12),
        _statTiles(c),
        const SizedBox(height: 14),
        _subjectFilterBar(),
        const SizedBox(height: 10),
        _statusChips(),
        const SizedBox(height: 10),
        _dueChips(),
        const SizedBox(height: 14),
        _tab('Assignments (${visible.length})', Icons.checklist_rounded),
        const SizedBox(height: 10),
        if (visible.isEmpty)
          _emptyState()
        else
          ...visible.map((h) => _studentCard(h)),
      ],
    );
  }

  Widget _progressBanner(Map<String, int> c) {
    final total = c['total'] ?? 0;
    final done = (c['submitted'] ?? 0) + (c['evaluated'] ?? 0);
    final progress = total == 0 ? 0.0 : done / total;
    final pending = c['pending'] ?? 0;
    return Container(
      padding: const EdgeInsets.all(16),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Stack(children: [
        Positioned(
          right: -8,
          top: -18,
          child: Icon(Icons.menu_book_rounded,
              size: 100, color: Colors.white.withOpacity(.10)),
        ),
        Row(children: [
          SizedBox.square(
            dimension: 72,
            child: Stack(fit: StackFit.expand, children: [
              CircularProgressIndicator(
                value: progress.clamp(0.0, 1.0).toDouble(),
                strokeWidth: 8,
                color: Colors.white,
                backgroundColor: Colors.white24,
              ),
              Center(
                  child: _t('${(progress * 100).round()}%', 16, Colors.white,
                      FontWeight.w900)),
            ]),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _t('Your progress', 12, Colors.white70),
                _t('$done of $total completed', 17, Colors.white,
                    FontWeight.w800),
                const SizedBox(height: 2),
                _t(
                    pending == 0
                        ? 'You are all caught up'
                        : '$pending still to do',
                    12,
                    Colors.white),
              ],
            ),
          ),
        ]),
      ]),
    );
  }

  Widget _statTiles(Map<String, int> c) {
    final items = [
      ('Pending', c['pending'] ?? 0, AppColors.warning, Icons.schedule_rounded),
      ('Submitted', c['submitted'] ?? 0, _submittedGreen, Icons.upload_rounded),
      ('Overdue', c['overdue'] ?? 0, AppColors.danger, Icons.error_rounded),
      ('Evaluated', c['evaluated'] ?? 0, AppColors.purple, Icons.grade_rounded),
    ];
    return Row(children: [
      for (var i = 0; i < items.length; i++) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: _tint(items[i].$3, .08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: items[i].$3.withOpacity(.18)),
            ),
            child: Column(children: [
              Icon(items[i].$4, color: items[i].$3, size: 20),
              const SizedBox(height: 4),
              _t('${items[i].$2}', 18, items[i].$3, FontWeight.w900),
              _t(items[i].$1, 10.5, AppColors.textPrimary, FontWeight.w700),
            ]),
          ),
        ),
      ],
    ]);
  }

  Widget _subjectFilterBar() {
    final opts = _subjectOptions;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: _cardDeco(),
      child: DropdownButtonFormField<String>(
        value: _subjectFilter,
        isExpanded: true,
        decoration: const InputDecoration(
          border: InputBorder.none,
          prefixIcon:
              Icon(Icons.menu_book_rounded, size: 20, color: AppColors.primary),
          hintText: 'All subjects',
        ),
        items: [
          const DropdownMenuItem(value: null, child: Text('All subjects')),
          ...opts.map((o) => DropdownMenuItem(
                value: o.$1,
                child:
                    Text(o.$2, maxLines: 1, overflow: TextOverflow.ellipsis),
              )),
        ],
        onChanged: (v) => setState(() => _subjectFilter = v),
      ),
    );
  }

  Widget _statusChips() {
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _studentFilters.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (ctx, i) {
          final f = _studentFilters[i];
          return _filterPill(
              f.$2, _statusFilter == f.$1, () => setState(() => _statusFilter = f.$1));
        },
      ),
    );
  }

  Widget _dueChips() {
    final opts = [
      ('all', 'Any due date', Icons.all_inclusive_rounded),
      ('week', 'Next 7 days', Icons.date_range_rounded),
      ('overdue', 'Overdue', Icons.error_outline_rounded),
    ];
    return Row(children: [
      for (var i = 0; i < opts.length; i++) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(
          child: GestureDetector(
            onTap: () => setState(() => _dueFilter = opts[i].$1),
            child: Container(
              height: 40,
              decoration: BoxDecoration(
                color: _dueFilter == opts[i].$1
                    ? AppColors.accent
                    : AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: _dueFilter == opts[i].$1
                        ? AppColors.accent
                        : AppColors.border),
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(opts[i].$3,
                    size: 15,
                    color: _dueFilter == opts[i].$1
                        ? AppColors.textOnPrimary
                        : AppColors.textMuted),
                const SizedBox(width: 5),
                Flexible(
                  child: _t(
                      opts[i].$2,
                      11.5,
                      _dueFilter == opts[i].$1
                          ? AppColors.textOnPrimary
                          : AppColors.textPrimary,
                      FontWeight.w700),
                ),
              ]),
            ),
          ),
        ),
      ],
    ]);
  }

  Future<void> _openDetail(Homework h) async {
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
  }

  Widget _studentCard(Homework h) {
    final status = h.studentStatus ?? 'PENDING';
    final color = _statusColor(status);
    final due = DateTime.tryParse(h.dueDate);
    final overdue = status == 'OVERDUE';
    final subject = [
      if ((h.subjectName ?? '').isNotEmpty) h.subjectName!,
      if ((h.subjectCode ?? '').isNotEmpty) '(${h.subjectCode})',
    ].join(' ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _openDetail(h),
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: _cardDeco(border: overdue ? AppColors.danger : null),
            child: IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Container(width: 5, color: color),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            _pill(status, color),
                            const Spacer(),
                            if (h.attachmentUrls.isNotEmpty)
                              const Icon(Icons.attach_file_rounded,
                                  size: 16, color: AppColors.textMuted),
                          ]),
                          const SizedBox(height: 8),
                          _t(h.title, 15, AppColors.textPrimary, FontWeight.w800, 2),
                          const SizedBox(height: 6),
                          if (subject.isNotEmpty)
                            Row(children: [
                              const Icon(Icons.menu_book_rounded,
                                  size: 14, color: AppColors.accent),
                              const SizedBox(width: 6),
                              Expanded(
                                  child: _t(subject, 12, AppColors.accent)),
                            ]),
                          if ((h.teacherName ?? '').isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Row(children: [
                              const Icon(Icons.person_rounded,
                                  size: 14, color: AppColors.textMuted),
                              const SizedBox(width: 6),
                              Expanded(
                                  child: _t(h.teacherName!, 12,
                                      AppColors.textMuted, FontWeight.w500)),
                            ]),
                          ],
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 7),
                            decoration: BoxDecoration(
                              color: _tint(
                                  overdue
                                      ? AppColors.danger
                                      : AppColors.primary,
                                  .08),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(children: [
                              Icon(
                                  overdue
                                      ? Icons.error_rounded
                                      : Icons.event_rounded,
                                  size: 15,
                                  color: overdue
                                      ? AppColors.danger
                                      : AppColors.primary),
                              const SizedBox(width: 6),
                              Expanded(
                                child: _t(
                                    due == null
                                        ? 'Due ${h.dueDate}'
                                        : 'Due ${_fmt(due)}${overdue ? ' · Overdue' : ''}',
                                    12,
                                    overdue
                                        ? AppColors.danger
                                        : AppColors.textPrimary,
                                    FontWeight.w700),
                              ),
                              const Icon(Icons.chevron_right_rounded,
                                  size: 20, color: AppColors.textMuted),
                            ]),
                          ),
                          if (h.isEvaluated && h.mySubmission != null) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: _tint(AppColors.purple, .08),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(children: [
                                const Icon(Icons.grade_rounded,
                                    size: 16, color: AppColors.purple),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: _t(
                                      [
                                        if ((h.mySubmission!.grade ?? '')
                                            .isNotEmpty)
                                          'Grade: ${h.mySubmission!.grade}',
                                        if ((h.mySubmission!.feedback ?? '')
                                            .isNotEmpty)
                                          h.mySubmission!.feedback!,
                                      ].join(' · '),
                                      12,
                                      AppColors.textPrimary,
                                      FontWeight.w600,
                                      2),
                                ),
                              ]),
                            ),
                          ],
                        ]),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  // ── Admin / teacher ────────────────────────────────────────────────

  Widget _adminBody() {
    final visible = _visible;
    return ListView(
      padding: EdgeInsets.fromLTRB(
          12, 10, 12, 96 + MediaQuery.of(context).padding.bottom),
      children: [
        if (_stats != null) ...[
          _statsStrip(_stats!),
          const SizedBox(height: 14),
        ],
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _adminFilters.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (ctx, i) {
              final f = _adminFilters[i];
              return _filterPill(f.$2, _statusFilter == f.$1, () {
                setState(() => _statusFilter = f.$1);
                _load(showSpinner: false);
              });
            },
          ),
        ),
        const SizedBox(height: 14),
        _tab('Assignments (${visible.length})', Icons.checklist_rounded),
        const SizedBox(height: 10),
        if (visible.isEmpty) _emptyState() else ...visible.map(_adminCard),
      ],
    );
  }

  Widget _statsStrip(HomeworkStats s) {
    final items = [
      ('Total', s.total, AppColors.accent, Icons.assignment_rounded),
      ('Published', s.published, AppColors.success, Icons.public_rounded),
      ('Submissions', s.submissions, AppColors.primary, Icons.upload_rounded),
      ('To Grade', s.pendingGrading, AppColors.warning, Icons.grading_rounded),
    ];
    return Row(children: [
      for (var i = 0; i < items.length; i++) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: _tint(items[i].$3, .08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: items[i].$3.withOpacity(.18)),
            ),
            child: Column(children: [
              Icon(items[i].$4, color: items[i].$3, size: 20),
              const SizedBox(height: 4),
              _t(items[i].$2.toString(), 19, items[i].$3, FontWeight.w900),
              _t(items[i].$1, 10.5, AppColors.textPrimary, FontWeight.w700),
            ]),
          ),
        ),
      ],
    ]);
  }

  Widget _adminCard(Homework h) {
    final color = _adminStatusColor(h.status);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _openDetail(h),
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: _cardDeco(),
            child: IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Container(width: 5, color: color),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(children: [
                      Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _pill(h.status, color),
                              const SizedBox(height: 8),
                              _t(h.title, 15, AppColors.textPrimary,
                                  FontWeight.w800, 2),
                              if ((h.subjectName ?? '').isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Row(children: [
                                  const Icon(Icons.menu_book_rounded,
                                      size: 14, color: AppColors.accent),
                                  const SizedBox(width: 6),
                                  Expanded(
                                      child: _t(h.subjectName!, 12.5,
                                          AppColors.accent)),
                                ]),
                              ],
                              const SizedBox(height: 6),
                              Row(children: [
                                const Icon(Icons.event_rounded,
                                    size: 14, color: AppColors.textMuted),
                                const SizedBox(width: 6),
                                Expanded(
                                    child: _t('Due ${_fmtDate(h.dueDate)}',
                                        12.5, AppColors.textPrimary)),
                              ]),
                            ]),
                      ),
                      const SizedBox(width: 8),
                      CircleAvatar(
                        radius: 15,
                        backgroundColor: _tint(AppColors.primary, .14),
                        child: const Icon(Icons.chevron_right_rounded,
                            size: 20, color: AppColors.primary),
                      ),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  // ── Shared ─────────────────────────────────────────────────────────

  Widget _emptyState() => Center(
        child: Padding(
          padding: const EdgeInsets.only(top: 32, left: 24, right: 24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            CircleAvatar(
              radius: 36,
              backgroundColor: _tint(AppColors.primary, .10),
              child: const Icon(Icons.assignment_rounded,
                  color: AppColors.primary, size: 36),
            ),
            const SizedBox(height: 16),
            _t('No homework', 16, AppColors.primary, FontWeight.w800),
            const SizedBox(height: 4),
            _t('Assignments will appear here.', 13, AppColors.textMuted),
          ]),
        ),
      );

  Widget _errorState() => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: _tint(AppColors.danger, .10),
              child: const Icon(Icons.cloud_off_rounded,
                  size: 32, color: AppColors.danger),
            ),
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
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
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
          ]),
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