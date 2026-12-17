import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/discipline_models.dart';
import '../../data/discipline_repository.dart';
import 'create_case_page.dart';
import 'discipline_analytics_page.dart';
import 'discipline_case_detail_page.dart';

class DisciplineCasesPage extends ConsumerStatefulWidget {
  final String? collegeId;
  final bool canManage;
  final bool canApprove;
  final bool canAppeal;
  const DisciplineCasesPage({
    super.key,
    this.collegeId,
    this.canManage = false,
    this.canApprove = false,
    this.canAppeal = false,
  });

  @override
  ConsumerState<DisciplineCasesPage> createState() =>
      _DisciplineCasesPageState();
}

class _DisciplineCasesPageState extends ConsumerState<DisciplineCasesPage> {
  List<DisciplineCase> _cases = [];
  DisciplineStats? _stats;
  bool _loading = true;
  String _statusFilter = '';

  static const _filters = [
    ('', 'All'),
    ('SUBMITTED', 'Submitted'),
    ('UNDER_REVIEW', 'In Review'),
    ('ACTIONED', 'Actioned'),
    ('CLOSED', 'Closed'),
  ];

  // Premium tokens
  static const _ink = AppColors.primary;
  static const _muted = Color(0xFF6B5D57);
  static const _line = AppColors.border;

  LinearGradient get _heroGradient => LinearGradient(
        colors: [AppColors.primary, AppColors.primaryLight],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool showSpinner = true}) async {
    if (showSpinner) setState(() => _loading = true);
    try {
      final cases = await disciplineRepositoryProvider.list(
        overrideCollegeId: widget.collegeId,
        status: _statusFilter.isEmpty ? null : _statusFilter,
        take: 100,
      );
      DisciplineStats? stats;
      try {
        stats = await disciplineRepositoryProvider
            .stats(overrideCollegeId: widget.collegeId);
      } catch (_) {}
      if (mounted) {
        setState(() {
          _cases = cases;
          _stats = stats;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _snack('Error: $e');
      }
    }
  }

  Future<void> _openCreate() async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
          builder: (_) => CreateCasePage(collegeId: widget.collegeId)),
    );
    if (created == true) _load(showSpinner: false);
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    final role = ref.read(authProvider).user?.role ?? '';
    final isAdmin = role == 'COLLEGE_ADMIN' || role == 'SUPER_ADMIN';
    return Scaffold(
      backgroundColor: AppColors.surfaceAlt,
      floatingActionButton: widget.canManage
          ? FloatingActionButton.extended(
              onPressed: _openCreate,
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.textOnPrimary,
              elevation: 4,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              icon: const Icon(Icons.add_rounded),
              label: const Text('New Case',
                  style: TextStyle(fontWeight: FontWeight.w800)),
            )
          : null,
      body: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverAppBar(
        foregroundColor: AppColors.textOnPrimary,
        backgroundColor: AppColors.primary,
            pinned: true,
            elevation: 0,
            scrolledUnderElevation: 0,
            automaticallyImplyLeading: false,
            flexibleSpace:
                Container(decoration: BoxDecoration(gradient: _heroGradient)),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded,
                  color: Colors.white, size: 18),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            title: const Text('Discipline',
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 19,
                    letterSpacing: 0.2)),
            actions: [
              if (isAdmin)
                FilledButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => DisciplineAnalyticsPage(collegeId: widget.collegeId),
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  icon: const Icon(Icons.analytics_rounded, size: 18),
                  label: const Text('Analytics', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                ),
            ],
          ),
          if (_stats != null) SliverToBoxAdapter(child: _statsCard(_stats!)),
          SliverToBoxAdapter(child: _filterBar()),
          _loading
              ? const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                      child: CircularProgressIndicator(
                          color: AppColors.primary)))
              : _cases.isEmpty
                  ? SliverFillRemaining(
                      hasScrollBody: false,
                      child: _empty(),
                    )
                  : SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (ctx, i) => _caseCard(_cases[i]),
                          childCount: _cases.length,
                        ),
                      ),
                    ),
        ],
      ),
    );
  }

  Widget _statsCard(DisciplineStats s) {
    final items = [
      ('Total', s.total, AppColors.primary, Icons.folder_copy_rounded),
      ('Pending', s.pending, AppColors.warning, Icons.pending_actions_rounded),
      ('Actioned', s.actioned, AppColors.danger, Icons.gavel_rounded),
      ('Appeals', s.appeals, AppColors.accent, Icons.gpp_maybe_rounded),
    ];
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _line),
        boxShadow: [
          BoxShadow(
              color: AppColors.primary.withOpacity(0.08),
              blurRadius: 22,
              offset: const Offset(0, 10)),
        ],
      ),
      child: Row(
        children: items.map((e) {
          final color = e.$3;
          return Expanded(
            child: Column(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(e.$4, color: color, size: 18),
                ),
                const SizedBox(height: 8),
                Text(e.$2.toString(),
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: color,
                        letterSpacing: -0.5)),
                const SizedBox(height: 2),
                Text(e.$1,
                    style: const TextStyle(fontSize: 10.5, color: _muted)),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _filterBar() {
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: _filters.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (ctx, i) {
          final f = _filters[i];
          final active = _statusFilter == f.$1;
          return GestureDetector(
            onTap: () {
              setState(() => _statusFilter = f.$1);
              _load();
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                gradient: active ? _heroGradient : null,
                color: active ? null : AppColors.surface,
                borderRadius: BorderRadius.circular(20),
                border:
                    Border.all(color: active ? AppColors.primary : _line),
                boxShadow: active
                    ? [
                        BoxShadow(
                            color: AppColors.primary.withOpacity(0.28),
                            blurRadius: 10,
                            offset: const Offset(0, 4)),
                      ]
                    : null,
              ),
              child: Text(f.$2,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: active ? Colors.white : _ink)),
            ),
          );
        },
      ),
    );
  }

  Widget _empty() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.primary.withOpacity(0.12),
                  AppColors.primary.withOpacity(0.04),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.gavel_rounded,
                color: AppColors.primary, size: 40),
          ),
          const SizedBox(height: 16),
          const Text('No cases yet',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: _ink)),
          const SizedBox(height: 6),
          const Text('Discipline cases will appear here.',
              style: TextStyle(fontSize: 13, color: _muted)),
        ],
      ),
    );
  }

  Widget _caseCard(DisciplineCase c) {
    final sevColor = _sevColor(c.severity);
    final stColor = _statusColor(c.status);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _line),
        boxShadow: [
          BoxShadow(
              color: const Color(0xFF2B1A20).withOpacity(0.05),
              blurRadius: 18,
              offset: const Offset(0, 8)),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () async {
            final role = ref.read(authProvider).user?.role ?? '';
            final isAdmin = role == 'COLLEGE_ADMIN' || role == 'SUPER_ADMIN';
            await Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => DisciplineCaseDetailPage(
                      caseId: c.id,
                      collegeId: widget.collegeId,
                      canApprove: widget.canApprove,
                      canAppeal: widget.canAppeal,
                      canDelete: isAdmin)),
            );
            _load(showSpinner: false);
          },
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border(
                left: BorderSide(color: sevColor, width: 4),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _statusPill(_statusLabel(c.status), stColor),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceAlt,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(c.caseNo,
                          style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: _muted)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(c.title,
                    style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: _ink,
                        letterSpacing: -0.2)),
                const SizedBox(height: 5),
                Text(
                  c.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: _muted),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: sevColor.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                                color: sevColor, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 5),
                          Text(c.severity[0] +
                              c.severity.substring(1).toLowerCase(),
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: sevColor)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Icon(Icons.person_rounded,
                        size: 14, color: _muted),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(c.studentName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: _ink)),
                    ),
                    if (c.appealsCount > 0) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.warning.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.gpp_maybe_rounded,
                                size: 13, color: AppColors.warning),
                            const SizedBox(width: 3),
                            Text('${c.appealsCount}',
                                style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.warning)),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _statusPill(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withOpacity(0.25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration:
                  BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
            Text(label,
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: color)),
          ],
        ),
      );

  Color _sevColor(String s) {
    switch (s) {
      case 'CRITICAL':
        return AppColors.danger;
      case 'HIGH':
        return const Color(0xFFC0392B);
      case 'MEDIUM':
        return AppColors.warning;
      default:
        return AppColors.success;
    }
  }

  Color _statusColor(String s) {
    switch (s) {
      case 'SUBMITTED':
        return AppColors.accent;
      case 'UNDER_REVIEW':
        return AppColors.warning;
      case 'ACTIONED':
        return AppColors.danger;
      case 'CLOSED':
        return AppColors.success;
      default:
        return AppColors.textMuted;
    }
  }

  String _statusLabel(String s) {
    switch (s) {
      case 'SUBMITTED':
        return 'Submitted';
      case 'UNDER_REVIEW':
        return 'In Review';
      case 'ACTIONED':
        return 'Actioned';
      case 'CLOSED':
        return 'Closed';
      default:
        return s;
    }
  }
}
