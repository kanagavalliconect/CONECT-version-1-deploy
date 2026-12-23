import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/discipline_models.dart';
import '../../data/discipline_repository.dart';
import 'create_case_page.dart';
import 'discipline_analytics_page.dart';
import 'discipline_case_detail_page.dart';

const _background = Color(0xFFFAF9FC);
const _textPrimary = Color(0xFF1F1420);
const _muted = Color(0xFF6B6472);
const _border = Color(0xFFECE7EE);
const _gradient = LinearGradient(
  colors: [AppColors.primary, AppColors.secondary],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

TextStyle _ts(double size,
        [Color color = _textPrimary, FontWeight weight = FontWeight.w600]) =>
    TextStyle(fontSize: size, color: color, fontWeight: weight);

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

  bool get _isAdmin {
    final role = ref.read(authProvider).user?.role ?? '';
    return role == 'COLLEGE_ADMIN' || role == 'SUPER_ADMIN';
  }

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
        stats = await disciplineRepositoryProvider.stats(
            overrideCollegeId: widget.collegeId);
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
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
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

  Future<void> _openCase(DisciplineCase c) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DisciplineCaseDetailPage(
          caseId: c.id,
          collegeId: widget.collegeId,
          canApprove: widget.canApprove,
          canAppeal: widget.canAppeal,
          canDelete: _isAdmin,
        ),
      ),
    );
    if (mounted) _load(showSpinner: false);
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: Scaffold(
          backgroundColor: _background,
          floatingActionButton: widget.canManage
              ? FloatingActionButton.extended(
                  onPressed: _openCreate,
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.textOnPrimary,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('New Case'),
                )
              : null,
          body: Column(children: [
            _header(),
            Expanded(
              child: RefreshIndicator(
                color: AppColors.primary,
                onRefresh: () => _load(showSpinner: false),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                      12, 10, 12, 96 + MediaQuery.of(context).padding.bottom),
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 600),
                        child: Column(children: [
                          if (_stats != null) ...[
                            _statsPanel(_stats!),
                            const SizedBox(height: 14),
                          ],
                          _filterBar(),
                          const SizedBox(height: 12),
                          if (_loading)
                            const Padding(
                              padding: EdgeInsets.all(40),
                              child: CircularProgressIndicator(
                                  color: AppColors.primary),
                            )
                          else if (_cases.isEmpty)
                            _empty()
                          else
                            for (final c in _cases) _caseCard(c),
                        ]),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _header() {
    return ClipPath(
      clipper: _WaveClipper(),
      child: Container(
        decoration: const BoxDecoration(gradient: _gradient),
        padding: EdgeInsets.fromLTRB(
            4, MediaQuery.of(context).padding.top + 8, 8, 24),
        child: Row(children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          const Icon(Icons.gavel_rounded, size: 30, color: Colors.white),
          const SizedBox(width: 10),
          Container(width: 1, height: 34, color: Colors.white38),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Discipline',
                    style: _ts(18, Colors.white, FontWeight.w800)),
                Text('Manage student cases',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _ts(12, Colors.white)),
              ],
            ),
          ),
          if (_isAdmin)
            IconButton(
              tooltip: 'Analytics',
              icon: const Icon(Icons.analytics_rounded, color: Colors.white),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => DisciplineAnalyticsPage(
                        collegeId: widget.collegeId)),
              ),
            ),
        ]),
      ),
    );
  }

  BoxDecoration get _cardDecoration => BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: AppColors.primary.withOpacity(0.10),
              blurRadius: 12,
              offset: const Offset(0, 4)),
        ],
      );

  Widget _statsPanel(DisciplineStats s) {
    final items = [
      ('Total', s.total, AppColors.primary, Icons.folder_copy_rounded),
      ('Pending', s.pending, AppColors.warning, Icons.pending_actions_rounded),
      ('Actioned', s.actioned, AppColors.danger, Icons.gavel_rounded),
      ('Appeals', s.appeals, AppColors.accent, Icons.gpp_maybe_rounded),
    ];
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: _cardDecoration,
      child: Column(children: [
        Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: const BoxDecoration(gradient: _gradient),
          child: Row(children: [
            const Icon(Icons.bar_chart_rounded, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Text('Case Overview',
                style: _ts(14, Colors.white, FontWeight.w800)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          child: Row(children: [
            for (final (label, value, color, icon) in items)
              Expanded(
                child: Column(children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: color.withOpacity(0.12),
                    child: Icon(icon, color: color, size: 19),
                  ),
                  const SizedBox(height: 6),
                  Text('$value', style: _ts(20, color, FontWeight.w900)),
                  Text(label, style: _ts(11, _muted)),
                ]),
              ),
          ]),
        ),
      ]),
    );
  }

  Widget _filterBar() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final (value, label) in _filters)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(label),
              selected: _statusFilter == value,
              showCheckmark: false,
              selectedColor: AppColors.primary,
              backgroundColor: AppColors.surface,
              side: const BorderSide(color: _border),
              shape: const StadiumBorder(),
              labelStyle: _ts(
                  13,
                  _statusFilter == value ? Colors.white : AppColors.primary,
                  FontWeight.w700),
              onSelected: (_) {
                setState(() => _statusFilter = value);
                _load();
              },
            ),
          ),
      ]),
    );
  }

  Widget _empty() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
      decoration: _cardDecoration,
      child: Column(children: [
        CircleAvatar(
          radius: 34,
          backgroundColor: AppColors.primary.withOpacity(0.10),
          child: const Icon(Icons.gavel_rounded,
              color: AppColors.primary, size: 34),
        ),
        const SizedBox(height: 14),
        Text('No cases yet', style: _ts(16, _textPrimary, FontWeight.w800)),
        const SizedBox(height: 4),
        Text('Discipline cases will appear here.', style: _ts(13, _muted)),
      ]),
    );
  }

  Widget _caseCard(DisciplineCase c) {
    final sevColor = _sevColor(c.severity);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: _cardDecoration,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openCase(c),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: sevColor, width: 4)),
            ),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                _pill(_statusLabel(c.status), _statusColor(c.status)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(c.caseNo,
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _ts(11, _muted, FontWeight.w700)),
                ),
              ]),
              const SizedBox(height: 10),
              Text(c.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: _ts(15, _textPrimary, FontWeight.w800)),
              const SizedBox(height: 4),
              Text(c.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: _ts(13, _muted, FontWeight.w400)),
              const Divider(height: 20, color: _border),
              Row(children: [
                const Icon(Icons.person_rounded,
                    size: 16, color: AppColors.primary),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(c.studentName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _ts(12.5, _textPrimary, FontWeight.w700)),
                ),
                if (c.appealsCount > 0) ...[
                  _pill('${c.appealsCount} appeal', AppColors.warning),
                  const SizedBox(width: 6),
                ],
                _pill(_title(c.severity), sevColor),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _pill(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(label, style: _ts(11, color, FontWeight.w800)),
      );

  String _title(String s) =>
      s.isEmpty ? s : s[0] + s.substring(1).toLowerCase();

  Color _sevColor(String s) => switch (s) {
        'CRITICAL' => AppColors.danger,
        'HIGH' => const Color(0xFFC0392B),
        'MEDIUM' => AppColors.warning,
        _ => AppColors.success,
      };

  Color _statusColor(String s) => switch (s) {
        'SUBMITTED' => AppColors.accent,
        'UNDER_REVIEW' => AppColors.warning,
        'ACTIONED' => AppColors.danger,
        'CLOSED' => AppColors.success,
        _ => AppColors.textMuted,
      };

  String _statusLabel(String s) => switch (s) {
        'SUBMITTED' => 'Submitted',
        'UNDER_REVIEW' => 'In Review',
        'ACTIONED' => 'Actioned',
        'CLOSED' => 'Closed',
        _ => s,
      };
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