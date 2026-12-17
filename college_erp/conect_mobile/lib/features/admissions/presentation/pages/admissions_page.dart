import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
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

  List<AdmissionModel> _items = [];
  AdmissionStats? _stats;
  final Map<String, String> _courseNames = {};

  // Premium tokens
  static const _ink = AppColors.primary;
  static const _muted = Color(0xFF6B5D57);
  static const _line = AppColors.border;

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

  Future<void> _load({bool more = false}) async {
    if (more) {
      setState(() => _loadingMore = true);
    } else {
      setState(() => _loading = true);
    }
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
      final data =
          (listRes['data'] as List?)?.map((e) => AdmissionModel.fromJson((e as Map).cast<String, dynamic>())).toList() ?? [];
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
        });
        _snack('Error: $e');
      }
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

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

  LinearGradient get _heroGradient => LinearGradient(
        colors: [AppColors.primary, AppColors.primaryLight],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      floatingActionButton: SafeArea(
        top: false,
        bottom: true,
        child: FloatingActionButton.extended(
          onPressed: () async {
            await Navigator.push(context,
                MaterialPageRoute(builder: (_) => AdmissionFormPage(collegeId: widget.collegeId)));
            _load();
          },
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.textOnPrimary,
          elevation: 4,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          icon: const Icon(Icons.person_add_alt_1_rounded),
          label: const Text('New Admission',
              style: TextStyle(fontWeight: FontWeight.w800)),
        ),
      ),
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
            flexibleSpace: Container(decoration: BoxDecoration(gradient: _heroGradient)),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded,
                  color: Colors.white, size: 18),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            title: const Text('Admissions',
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 19,
                    letterSpacing: 0.2)),
            actions: [
              FilledButton.icon(
                onPressed: () async {
                  await Navigator.push(context,
                      MaterialPageRoute(builder: (_) => AdmissionAnalyticsPage(collegeId: widget.collegeId)));
                  _load();
                },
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
          SliverToBoxAdapter(child: _statsCard()),
          SliverToBoxAdapter(child: _searchBar()),
          SliverToBoxAdapter(child: _filterChips()),
          _loading
              ? const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                      child: CircularProgressIndicator(color: AppColors.primary)),
                )
              : _items.isEmpty
                  ? SliverFillRemaining(hasScrollBody: false, child: _emptyState())
                  : SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        16, 4, 16, 4 + MediaQuery.of(context).padding.bottom,
                      ),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (ctx, i) {
                            if (i == _items.length && _hasMore) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                child: Center(
                                  child: TextButton(
                                    onPressed:
                                        _loadingMore ? null : () => _load(more: true),
                                    child:
                                        Text(_loadingMore ? 'Loading...' : 'Load more'),
                                  ),
                                ),
                              );
                            }
                            return _card(_items[i]);
                          },
                          childCount: _items.length + (_hasMore ? 1 : 0),
                        ),
                      ),
                    ),
        ],
      ),
    );
  }

  Widget _statsCard() {
    final s = _stats;
    final items = [
      ['Total', s?.total ?? 0, AppColors.primary, Icons.groups_rounded],
      ['New', s?.newCount ?? 0, AppColors.accent, Icons.person_add_alt_rounded],
      ['Shortlisted', s?.shortlisted ?? 0, AppColors.warning, Icons.star_rounded],
      ['Admitted', s?.admitted ?? 0, AppColors.success, Icons.verified_rounded],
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
          final color = e[2] as Color;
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
                  child: Icon(e[3] as IconData, color: color, size: 18),
                ),
                const SizedBox(height: 8),
                Text('${e[1]}',
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: color,
                        letterSpacing: -0.5)),
                const SizedBox(height: 2),
                Text('${e[0]}',
                    style: const TextStyle(fontSize: 10.5, color: _muted)),
        ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _searchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Container(
        height: 50,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _line),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.03),
                blurRadius: 12,
                offset: const Offset(0, 4)),
          ],
        ),
        child: TextField(
          controller: _searchCtrl,
          onSubmitted: (_) => _load(),
          style: const TextStyle(fontSize: 14, color: _ink),
          decoration: InputDecoration(
            hintText: 'Search name / application no',
            hintStyle: const TextStyle(fontSize: 13, color: _muted),
            prefixIcon: const Icon(Icons.search_rounded, color: _muted, size: 22),
            suffixIcon: _searchCtrl.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded, color: _muted, size: 18),
                    onPressed: () {
                      _searchCtrl.clear();
                      _load();
                    },
                  )
                : null,
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
            isDense: true,
          ),
        ),
      ),
    );
  }

  Widget _filterChips() {
    const all = ['ALL', ...AdmissionStats.statuses];
    return SizedBox(
      height: 46,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        itemCount: all.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final s = all[i];
          final active = _status == s;
          return GestureDetector(
            onTap: () {
              setState(() => _status = s);
              _load();
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                gradient: active ? _heroGradient : null,
                color: active ? null : AppColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                    color: active ? AppColors.primary : _line),
                boxShadow: active
                    ? [
                        BoxShadow(
                            color: AppColors.primary.withOpacity(0.28),
                            blurRadius: 10,
                            offset: const Offset(0, 4)),
                      ]
                    : null,
              ),
              child: Text(
                s == 'ALL' ? 'All' : s[0] + s.substring(1).toLowerCase(),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: active ? Colors.white : _ink,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _card(AdmissionModel a) {
    final courseName = _courseNames[a.courseId] ?? a.courseId;
    final color = _statusColor(a.status);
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
            await Navigator.push(context,
                MaterialPageRoute(builder: (_) => AdmissionDetailPage(id: a.id, collegeId: widget.collegeId)));
            _load();
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                // Avatar with gradient ring
                Container(
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [color, color.withOpacity(0.55)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: CircleAvatar(
                    radius: 20,
                    backgroundColor: AppColors.surface,
                    child: Text(
                      a.studentName.isNotEmpty ? a.studentName[0].toUpperCase() : '?',
                      style: TextStyle(
                          color: color, fontWeight: FontWeight.w900, fontSize: 16),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(a.studentName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: _ink,
                              letterSpacing: -0.2)),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.badge_outlined,
                              size: 13, color: _muted),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(a.applicationNo,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 12, color: _muted)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          const Icon(Icons.menu_book_outlined,
                              size: 13, color: _muted),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(courseName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 12, color: _muted)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _statusPill(a.status, color),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _statusPill(String status, Color color) => Container(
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
            Text(status[0] + status.substring(1).toLowerCase(),
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: color)),
          ],
        ),
      );

  Widget _emptyState() {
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
            child: const Icon(Icons.assignment_ind_rounded,
                size: 40, color: AppColors.primary),
          ),
          const SizedBox(height: 16),
          const Text('No admissions yet',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: _ink)),
          const SizedBox(height: 6),
          const Text('Tap "New Admission" to add one',
              style: TextStyle(fontSize: 12.5, color: _muted)),
        ],
      ),
    );
  }
}
