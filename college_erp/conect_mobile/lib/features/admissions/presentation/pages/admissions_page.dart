import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../college_academic/data/college_academic_api.dart';
import '../../data/admissions_repository.dart';
import '../../data/models/admission_model.dart';
import 'admission_form_page.dart';
import 'admission_detail_page.dart';
import 'admission_analytics_page.dart';

class AdmissionsPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const AdmissionsPage({super.key, this.collegeId});

  @override
  ConsumerState<AdmissionsPage> createState() => _AdmissionsPageState();
}

class _AdmissionsPageState extends ConsumerState<AdmissionsPage> {
  String get _college =>
      widget.collegeId ?? ref.read(authProvider).user?.collegeId ?? '';

  final _searchCtrl = TextEditingController();
  String _status = 'ALL';
  int _page = 1;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  String? _error;

  List<AdmissionModel> _items = [];
  AdmissionStats? _stats;
  final Map<String, String> _courseNames = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load({bool more = false, bool showSpinner = true}) async {
    if (!mounted) return;
    setState(() {
      if (more) {
        _loadingMore = true;
      } else if (showSpinner) {
        _loading = true;
        _error = null;
      }
    });
    try {
      final repo = admissionsRepositoryProvider;
      final override = _college.isEmpty ? null : _college;
      final results = await Future.wait([
        repo.list(
          status: _status == 'ALL' ? null : _status,
          search: _searchCtrl.text.trim(),
          page: more ? _page + 1 : 1,
          overrideCollegeId: override,
        ),
        repo.stats(overrideCollegeId: override),
      ]);
      final listRes = results[0] as Map<String, dynamic>;
      final stats = results[1] as AdmissionStats;
      final data = (listRes['data'] as List?)
              ?.map((e) => AdmissionModel.fromJson(
                  (e as Map).cast<String, dynamic>()))
              .toList() ??
          [];
      final meta = (listRes['meta'] as Map?)?.cast<String, dynamic>() ?? {};
      if (mounted) {
        setState(() {
          _stats = stats;
          if (more) {
            _items.addAll(data);
            _page = _page + 1;
          } else {
            _items = data;
            _page = 1;
          }
          _hasMore = meta['hasNext'] == true;
          _loading = false;
          _loadingMore = false;
          _error = null;
        });
      }
      if (_courseNames.isEmpty && override != null) {
        final courses = await CollegeAcademicApi.instance.listCourses(override);
        if (mounted) {
          setState(() {
            for (final c in courses) {
              _courseNames[c.id] = c.name;
            }
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
          if (_items.isEmpty) _error = '$e';
        });
        if (_items.isNotEmpty) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text('Error: $e')));
        }
      }
    }
  }

  // Opens a page, then refreshes quietly on return.
  Future<void> _open(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    _load(showSpinner: false);
  }

  Color _statusColor(String s) {
    switch (s) {
      case 'ADMITTED':
        return AppColors.success;
      case 'REJECTED':
      case 'WITHDRAWN':
        return AppColors.danger;
      case 'SHORTLISTED':
        return AppColors.accent;
      case 'CONTACTED':
        return AppColors.warning;
      default:
        return AppColors.textMuted;
    }
  }

  String _label(String s) =>
      s.isEmpty ? s : s[0] + s.substring(1).toLowerCase();

  // ═════════════════════════ UI ═════════════════════════

  Text _t(String v, double size,
          [Color c = AppColors.textPrimary,
          FontWeight w = FontWeight.w600,
          int lines = 1]) =>
      Text(v,
          maxLines: lines,
          overflow: TextOverflow.ellipsis,
          style:
              TextStyle(fontSize: size, color: c, fontWeight: w, height: 1.25));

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

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: Scaffold(
          backgroundColor: AppColors.background,
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () =>
                _open(AdmissionFormPage(collegeId: widget.collegeId)),
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.textOnPrimary,
            shape: const StadiumBorder(),
            icon: const Icon(Icons.person_add_alt_1_rounded),
            label: const Text('New Admission',
                style: TextStyle(fontWeight: FontWeight.w800)),
          ),
          body: Column(children: [
            _header(),
            Expanded(
              child: SafeArea(
                top: false,
                bottom: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 600),
                    child: _body(),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _header() {
    final total = _stats?.total ?? 0;
    return ClipPath(
      clipper: _WaveClipper(),
      child: Container(
        decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
        padding: EdgeInsets.fromLTRB(
            4, MediaQuery.of(context).padding.top + 8, 4, 24),
        child: Row(children: [
          if (Navigator.canPop(context))
            IconButton(
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
              onPressed: () => Navigator.maybePop(context),
            )
          else
            const SizedBox(width: 12),
          const Icon(Icons.assignment_ind_rounded,
              size: 32, color: Colors.white),
          const SizedBox(width: 10),
          Container(width: 1, height: 34, color: Colors.white38),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _t('Admissions', 18, Colors.white, FontWeight.w800),
                _t('$total application${total == 1 ? '' : 's'}', 12,
                    Colors.white),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Analytics',
            icon: const Icon(Icons.analytics_rounded, color: Colors.white),
            onPressed: () =>
                _open(AdmissionAnalyticsPage(collegeId: widget.collegeId)),
          ),
        ]),
      ),
    );
  }

  Widget _body() {
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => _load(showSpinner: false),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(
            12, 10, 12, 96 + MediaQuery.of(context).padding.bottom),
        children: [
          _statTiles(),
          const SizedBox(height: 14),
          _searchBar(),
          const SizedBox(height: 10),
          _filterChips(),
          const SizedBox(height: 14),
          _tab('Applications (${_items.length}${_hasMore ? '+' : ''})'),
          const SizedBox(height: 10),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(40),
              child: Center(
                  child: CircularProgressIndicator(color: AppColors.primary)),
            )
          else if (_error != null)
            _message(Icons.cloud_off_rounded, AppColors.danger,
                'Could not load admissions', _error!,
                retry: true)
          else if (_items.isEmpty)
            _message(
                Icons.assignment_ind_rounded,
                AppColors.primary,
                'No admissions found',
                _status == 'ALL' && _searchCtrl.text.isEmpty
                    ? 'Tap "New Admission" to add one.'
                    : 'Try another search or filter.')
          else ...[
            ..._items.map(_card),
            if (_hasMore)
              TextButton(
                onPressed: _loadingMore ? null : () => _load(more: true),
                child: Text(_loadingMore ? 'Loading...' : 'Load more'),
              ),
          ],
        ],
      ),
    );
  }

  Widget _statTiles() {
    final s = _stats;
    final items = [
      ('Total', s?.total ?? 0, AppColors.primary, Icons.groups_rounded),
      ('New', s?.newCount ?? 0, AppColors.accent, Icons.person_add_alt_rounded),
      ('Shortlisted', s?.shortlisted ?? 0, AppColors.warning, Icons.star_rounded),
      ('Admitted', s?.admitted ?? 0, AppColors.success, Icons.verified_rounded),
    ];
    return Row(children: [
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
              FittedBox(
                  fit: BoxFit.scaleDown,
                  child: _t('${items[i].$2}', 18, items[i].$3, FontWeight.w900)),
              // Scales down so "Shortlisted" fits on narrow phones.
              FittedBox(
                  fit: BoxFit.scaleDown,
                  child: _t(items[i].$1, 10.5, AppColors.textPrimary,
                      FontWeight.w700)),
            ]),
          ),
        ),
      ],
    ]);
  }

  Widget _searchBar() {
    return Container(
      decoration: _cardDeco(),
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: _searchCtrl,
        builder: (context, value, _) => TextField(
          controller: _searchCtrl,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _load(),
          style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
          decoration: InputDecoration(
            hintText: 'Search name / application no',
            hintStyle:
                const TextStyle(fontSize: 13, color: AppColors.textMuted),
            prefixIcon: const Icon(Icons.search_rounded,
                color: AppColors.primary, size: 20),
            suffixIcon: value.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.close_rounded,
                        color: AppColors.textMuted, size: 18),
                    onPressed: () {
                      _searchCtrl.clear();
                      _load();
                    },
                  ),
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
      ),
    );
  }

  Widget _filterChips() {
    const all = ['ALL', ...AdmissionStats.statuses];
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: all.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final s = all[i];
          final active = _status == s;
          return Material(
            color:
                active ? AppColors.primary : _tint(AppColors.primary, .10),
            shape: const StadiumBorder(),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: () {
                setState(() => _status = s);
                _load();
              },
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                child: _t(
                    _label(s),
                    12.5,
                    active ? AppColors.textOnPrimary : AppColors.textPrimary,
                    FontWeight.w700),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _tab(String title) => Align(
        alignment: Alignment.centerLeft,
        child: ClipPath(
          clipper: _TabClipper(),
          child: Container(
            width: 220,
            height: 36,
            padding: const EdgeInsets.only(left: 14),
            decoration:
                const BoxDecoration(gradient: AppColors.primaryGradient),
            child: Row(children: [
              const Icon(Icons.checklist_rounded,
                  size: 18, color: Colors.white),
              const SizedBox(width: 8),
              _t(title, 14, Colors.white, FontWeight.w800),
            ]),
          ),
        ),
      );

  Widget _infoRow(IconData icon, String text, Color color) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Expanded(child: _t(text, 12, color)),
        ]),
      );

  Widget _card(AdmissionModel a) {
    final color = _statusColor(a.status);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: _cardDeco(),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _open(
                AdmissionDetailPage(id: a.id, collegeId: widget.collegeId)),
            child: Container(
              decoration: BoxDecoration(
                  border: Border(left: BorderSide(color: color, width: 5))),
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                        color: _tint(color, .14),
                        borderRadius: BorderRadius.circular(20)),
                    child: _t(a.status, 10.5, color, FontWeight.w900),
                  ),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _t(a.studentName, 15, AppColors.textPrimary,
                              FontWeight.w800, 2),
                          _infoRow(Icons.menu_book_rounded,
                              _courseNames[a.courseId] ?? a.courseId,
                              AppColors.accent),
                          _infoRow(Icons.badge_outlined, a.applicationNo,
                              AppColors.textMuted),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    CircleAvatar(
                      radius: 15,
                      backgroundColor: _tint(AppColors.primary, .14),
                      child: const Icon(Icons.chevron_right_rounded,
                          size: 20, color: AppColors.primary),
                    ),
                  ]),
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
            backgroundColor: _tint(color, .10),
            child: Icon(icon, color: color, size: 36),
          ),
          const SizedBox(height: 16),
          _t(title, 16, color, FontWeight.w800, 2),
          const SizedBox(height: 4),
          _t(text, 13, AppColors.textMuted, FontWeight.w500, 4),
          if (retry) ...[
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => _load(),
              style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry'),
            ),
          ],
        ]),
      );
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