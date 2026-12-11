import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shimmer/shimmer.dart';
import 'package:video_player/video_player.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../../../core/network/dio_client.dart';
import '../../../../core/network/community_client.dart';
import '../../../../shared/widgets/cached_image.dart';
import '../../../../features/auth/presentation/providers/auth_provider.dart';
import '../../data/feed_api.dart';
import '../../data/feed_models.dart';
import 'post_detail_page.dart';
import 'profile_page.dart';
import 'member_search_page.dart';

// ═══════════════════════════════════════════════════════════
//  DESIGN TOKENS (UI only)
// ═══════════════════════════════════════════════════════════
const double _s4 = 4;
const double _s8 = 8;
const double _s12 = 12;
const double _s16 = 16;
const double _s24 = 24;

const double _ctrl = 44;
const double _rCard = 24;
const double _rInner = 18;
const double _rCtrl = 14;

const Color _bg = Color(0xFFF5F6FA);
const Color _ink = Color(0xFF0F172A);
const Color _muted = Color(0xFF64748B);
const Color _line = Color(0xFFE8EAF2);
const Color _gold = Color(0xFFFFC53D);
const Color _goldDeep = Color(0xFFF0931E);
const Color _danger = Color(0xFFE5383B);

class FeedsPage extends ConsumerStatefulWidget {
  const FeedsPage({super.key, this.embedded = false, this.topBarTrailing});

  /// When embedded inside the college admin panel, the back button is hidden.
  final bool embedded;

  /// Optional widget shown in the top bar (e.g. the public notifications bell).
  final Widget? topBarTrailing;

  @override
  ConsumerState<FeedsPage> createState() => _FeedsPageState();
}

class _FeedsPageState extends ConsumerState<FeedsPage> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();

  String _filter = 'All'; // All | Breaking
  String _query = '';

  // Feed mode: For You (global, all colleges) vs Following (accounts you follow).
  bool _following = false;

  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  final List<FeedPost> _posts = [];
  int _page = 1;
  int _totalPages = 1;

  // Cached filtered list — recomputed only when posts/filter/query change,
  // never inside build(), to avoid O(n) work on every frame.
  List<FeedPost> _visibleCache = [];
  Timer? _debounce;

  static const List<String> _filters = [
    'All',
    'Achievements',
    'Events',
    'Notices',
    'Sports & Games',
    'Breaking',
  ];

  bool get _canPost {
    final u = ref.read(authProvider).user;
    return u != null &&
        (u.role == 'SUPER_ADMIN' ||
            u.role == 'COLLEGE_ADMIN' ||
            u.role == 'COLLEGE_FACULTY' ||
            u.role == 'TEACHER' ||
            u.role == 'COLLEGE_STUDENT' ||
            u.role == 'STUDENT' ||
            u.role == 'PARENT' ||
            u.role == 'PUBLIC');
  }

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 300) {
      _loadMore();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await FeedApi.instance.list(
          page: _page, take: 20, following: _following);
      if (!mounted) return;
      setState(() {
        _posts
          ..clear()
          ..addAll(res.posts);
        _totalPages = res.totalPages > 0 ? res.totalPages : 1;
        _recomputeVisible();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _page >= _totalPages) return;
    setState(() => _loadingMore = true);
    try {
      final next = _page + 1;
      final res = await FeedApi.instance.list(
          page: next, take: 20, following: _following);
      if (!mounted) return;
      setState(() {
        _page = next;
        _posts.addAll(res.posts);
        _totalPages = res.totalPages > 0 ? res.totalPages : _totalPages;
        _recomputeVisible();
        _loadingMore = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingMore = false);
    }
  }

  Future<void> _refresh() async {
    _page = 1;
    _posts.clear();
    await _load();
  }

  /// Silent reload of the first page (no full-screen spinner) so clap/repost/
  /// comment counts stay accurate after returning from a post's detail view.
  Future<void> _reloadCounts() async {
    try {
      final res = await FeedApi.instance.list(
          page: 1, take: 20, following: _following);
      if (!mounted) return;
      setState(() {
        _posts
          ..clear()
          ..addAll(res.posts);
        _page = 1;
        _totalPages = res.totalPages > 0 ? res.totalPages : 1;
        _recomputeVisible();
      });
    } catch (_) {}
  }

  bool _hasAny(FeedPost p, List<String> keywords) {
    final hay = [
      p.title,
      p.content ?? '',
      p.collegeName ?? '',
      p.author?.name ?? '',
    ].join(' ').toLowerCase();
    return keywords.any(hay.contains);
  }

  bool _matchesFilter(FeedPost p) {
    // Prefer the real category when the post has one (new posts).
    final cat = p.category;
    if (_filter != 'All' &&
        _filter != 'Breaking' &&
        cat != null &&
        cat.isNotEmpty) {
      return cat.toLowerCase() == _filter.toLowerCase();
    }
    switch (_filter) {
      case 'Achievements':
        return _hasAny(p, [
          'achiev',
          'award',
          'winner',
          'medal',
          'prize',
          'distinction',
          'topper',
          'rank',
          'gold',
        ]);
      case 'Events':
        return _hasAny(p, [
          'event',
          'fest',
          'celebration',
          'assembly',
          'workshop',
          'seminar',
          'conference',
          'cultural',
        ]);
      case 'Notices':
        return _hasAny(p, [
          'notice',
          'circular',
          'announcement',
          'advisory',
          'reminder',
          'deadline',
          'important',
        ]);
      case 'Sports & Games':
        return _hasAny(p, [
          'sport',
          'game',
          'tournament',
          'match',
          'athlet',
          'olympiad',
          'cricket',
          'football',
          'basketball',
        ]);
      case 'Breaking':
        return p.isBreaking;
      default:
        return true;
    }
  }

  void _recomputeVisible() {
    var list = _posts.where(_matchesFilter).toList();
    if (_query.isNotEmpty) {
      list = list
          .where((p) =>
              p.title.toLowerCase().contains(_query) ||
              (p.content ?? '').toLowerCase().contains(_query) ||
              (p.collegeName ?? '').toLowerCase().contains(_query) ||
              (p.author?.name ?? '').toLowerCase().contains(_query))
          .toList();
    }
    _visibleCache = list;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0.0, 0.32, 1.0],
            colors: [
              Color.lerp(AppColors.primary, Colors.white, .86)!,
              const Color(0xFFF8F7FB),
              const Color(0xFFEDEFF6),
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _topBar(),
              _feedModeBar(),
              _filterBar(),
              const SizedBox(height: _s8),
              Expanded(child: _body()),
            ],
          ),
        ),
      ),
      floatingActionButton: _canPost
          ? FloatingActionButton.extended(
              onPressed: () => _showCreatePost(context),
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              elevation: 6,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              icon: const Icon(Icons.edit_rounded, size: 18),
              label: const Text('Post',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      letterSpacing: .3)),
            )
          : null,
    );
  }

  // ───────────────────────── SHARED ─────────────────────────
  BoxDecoration _controlBox() => BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(_rCtrl),
        border: Border.all(color: _line),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(.04),
              blurRadius: 12,
              offset: const Offset(0, 4)),
        ],
      );

  Widget _sectionTitle(String title, {String? trailing}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _s16),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 16,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: _s8),
          Text(title,
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: _ink,
                  letterSpacing: -.2)),
          const Spacer(),
          if (trailing != null)
            Text(trailing,
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _muted)),
        ],
      ),
    );
  }

  // ───────────────────────── TOP BAR ─────────────────────────
  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(_s16, _s8, _s16, _s8),
      child: Row(
        children: [
          if (!widget.embedded) ...[
            GestureDetector(
              onTap: () => Navigator.of(context).maybePop(),
              child: Container(
                width: _ctrl,
                height: _ctrl,
                decoration: _controlBox(),
                child: const Icon(Icons.arrow_back_ios_new_rounded,
                    color: _ink, size: 18),
              ),
            ),
            const SizedBox(width: _s8),
          ],
          // Brand mark
          Container(
            width: _ctrl,
            height: _ctrl,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.primary,
                  Color.lerp(AppColors.primary, Colors.black, .35)!,
                ],
              ),
              boxShadow: [
                BoxShadow(
                    color: AppColors.primary.withOpacity(.30),
                    blurRadius: 12,
                    offset: const Offset(0, 5)),
              ],
            ),
            child: const Center(
              child: Text('Conect',
                  style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 11,
                      letterSpacing: .2)),
            ),
          ),
          const SizedBox(width: _s8),
          // Search (functional — filters real posts)
          Expanded(
            child: Container(
              height: _ctrl,
              decoration: _controlBox(),
              alignment: Alignment.center,
              child: TextField(
                controller: _searchController,
                onChanged: (v) {
                  _debounce?.cancel();
                  _debounce = Timer(const Duration(milliseconds: 250), () {
                    if (!mounted) return;
                    setState(() {
                      _query = v.toLowerCase();
                      _recomputeVisible();
                    });
                  });
                },
                style: const TextStyle(fontSize: 14, color: _ink),
                decoration: InputDecoration(
                  hintText: 'Search posts...',
                  hintStyle: const TextStyle(fontSize: 13, color: _muted),
                  prefixIcon:
                      const Icon(Icons.search_rounded, color: _muted, size: 22),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded,
                              color: _muted, size: 18),
                          onPressed: () {
                            _debounce?.cancel();
                            _searchController.clear();
                            setState(() {
                              _query = '';
                              _recomputeVisible();
                            });
                          },
                        )
                      : null,
                  filled: false,
                  fillColor: Colors.transparent,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding:
                      const EdgeInsets.symmetric(vertical: 12),
                  isDense: true,
                ),
              ),
            ),
          ),
          const SizedBox(width: _s8),
          Tooltip(
            message: 'Find members to follow',
            child: GestureDetector(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const MemberSearchPage()),
              ),
              child: Container(
                width: _ctrl,
                height: _ctrl,
                decoration: _controlBox(),
                child: const Icon(Icons.person_search_rounded,
                    color: AppColors.primary, size: 21),
              ),
            ),
          ),
          if (widget.topBarTrailing != null) ...[
            widget.topBarTrailing!,
            const SizedBox(width: _s8),
          ],
          // My profile (opens the connected user's profile)
          _myProfileButton(),
        ],
      ),
    );
  }

  Widget _myProfileButton() {
    final user = ref.read(authProvider).user;
    final name = user?.name ?? '';
    final initial = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : 'C';
    return GestureDetector(
      onTap: () {
        final id = user?.id;
        if (id == null || id.isEmpty) return;
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ProfilePage(userId: id)),
        );
      },
      child: Container(
        width: _ctrl,
        height: _ctrl,
        padding: const EdgeInsets.all(2.5),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.primary,
              Color.lerp(AppColors.primary, Colors.black, .35)!,
            ],
          ),
          boxShadow: [
            BoxShadow(
                color: AppColors.primary.withOpacity(.30),
                blurRadius: 12,
                offset: const Offset(0, 5)),
          ],
        ),
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Text(
            initial,
            style: const TextStyle(
              color: _ink,
              fontWeight: FontWeight.w900,
              fontSize: 16,
            ),
          ),
        ),
      ),
    );
  }

  // ───────────────────────── FILTER BAR ─────────────────────────
  IconData _filterIcon(String f) {
    switch (f) {
      case 'Achievements':
        return Icons.emoji_events_rounded;
      case 'Events':
        return Icons.event_rounded;
      case 'Notices':
        return Icons.campaign_rounded;
      case 'Sports & Games':
        return Icons.sports_soccer_rounded;
      case 'Breaking':
        return Icons.bolt_rounded;
      default:
        return Icons.grid_view_rounded;
    }
  }

  Widget _feedModeBar() {
    Widget seg(String label, bool value) {
      final active = _following == value;
      return Expanded(
        child: GestureDetector(
          onTap: active
              ? null
              : () {
                  setState(() => _following = value);
                  _page = 1;
                  _posts.clear();
                  _load();
                },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: active ? AppColors.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                  color: active ? Colors.white : _muted,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(_s16, _s4, _s16, _s8),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _line),
        ),
        child: Row(children: [seg('For You', false), seg('Following', true)]),
      ),
    );
  }

  Widget _filterBar() {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: _s16, vertical: 2),
        itemCount: _filters.length,
        separatorBuilder: (_, __) => const SizedBox(width: _s8),
        itemBuilder: (_, i) {
          final f = _filters[i];
          final active = _filter == f;
          return GestureDetector(
            onTap: () => setState(() {
              _filter = f;
              _recomputeVisible();
            }),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              padding: const EdgeInsets.symmetric(horizontal: _s16),
              decoration: BoxDecoration(
                color: active ? AppColors.primary : Colors.white,
                borderRadius: BorderRadius.circular(_rCtrl),
                border:
                    Border.all(color: active ? AppColors.primary : _line),
                boxShadow: active
                    ? [
                        BoxShadow(
                            color: AppColors.primary.withOpacity(.30),
                            blurRadius: 12,
                            offset: const Offset(0, 5)),
                      ]
                    : null,
              ),
              child: Row(
                children: [
                  Icon(_filterIcon(f),
                      size: 16, color: active ? Colors.white : _muted),
                  const SizedBox(width: 6),
                  Text(f,
                      style: TextStyle(
                        color: active ? Colors.white : _ink,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      )),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ───────────────────────── BODY ─────────────────────────
  Widget _stateBox(Widget child) {
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
            child: Padding(
          padding: const EdgeInsets.only(top: _s8, bottom: _s12),
          child: _sectionTitle('Latest updates'),
        )),
        SliverFillRemaining(hasScrollBody: false, child: Center(child: child)),
      ],
    );
  }

  Widget _body() {
    if (_loading) {
      return const _StateBoxLoader();
    }

    if (_error != null) {
      return _stateBox(
        Padding(
          padding: const EdgeInsets.fromLTRB(_s24, 0, _s24, 40),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(_s16),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.error_outline_rounded,
                    size: 40, color: Colors.redAccent),
              ),
              const SizedBox(height: _s12),
              Text(_error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13, color: Colors.redAccent)),
              const SizedBox(height: _s16),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(_rCtrl)),
                ),
                onPressed: _refresh,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    final posts = _visibleCache;
    final currentUserName = ref.read(authProvider).user?.name ?? 'You';

    if (posts.isEmpty) {
      return _stateBox(
        Padding(
          padding: const EdgeInsets.only(bottom: 40),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(.08),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.layers_rounded,
                    size: 44, color: AppColors.primary.withOpacity(.7)),
              ),
              const SizedBox(height: _s12),
              Text(
                _query.isNotEmpty || _filter != 'All'
                    ? 'No matching posts'
                    : 'No posts yet',
                style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: _ink),
              ),
              const SizedBox(height: 6),
              Text(
                _query.isNotEmpty || _filter != 'All'
                    ? 'Try a different search or filter'
                    : 'Start sharing campus updates.',
                style: const TextStyle(fontSize: 13, color: _muted),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _refresh,
      child: ListView.builder(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 96),
        itemCount: posts.length + 2,
        itemBuilder: (_, i) {
          if (i == 0) {
            return const Padding(
              padding: EdgeInsets.only(top: _s8, bottom: _s12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: SizedBox(),
              ),
            );
          }
          if (i == 1) {
            return Padding(
              padding: const EdgeInsets.only(bottom: _s12),
              child: _sectionTitle('Latest updates',
                  trailing: '${posts.length}'),
            );
          }
          final index = i - 2;
          if (index >= posts.length) {
            return _loadingMore
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: _s24),
                    child: Center(
                        child: SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2))),
                  )
                : const SizedBox(height: _s24);
          }
          final p = posts[index];
          return RepaintBoundary(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(_s16, 0, _s16, _s16),
              child: _PostCard(
                post: p,
                timeText: _timeAgo(p.publishedAt),
                canDelete: _canDelete(p),
                onDelete: () => _confirmDelete(p),
                onReload: _reloadCounts,
                currentUserName: currentUserName,
              ),
            ),
          );
        },
      ),
    );
  }

  String _timeAgo(DateTime d) {
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} mins ago';
    if (diff.inHours < 24) return '${diff.inHours} hrs ago';
    if (diff.inDays < 7) return '${diff.inDays} days ago';
    return DateFormat('MMM d, yyyy').format(d);
  }

  // Who can delete: SUPER_ADMIN (any post); COLLEGE_ADMIN (only their OWN
  // college's posts); everyone else only their own posts.
  bool _canDelete(FeedPost p) {
    final u = ref.read(authProvider).user;
    if (u == null) return false;
    if (u.role == 'SUPER_ADMIN') return true;
    if (u.role == 'COLLEGE_ADMIN') return p.collegeId == u.collegeId;
    final aid = p.authorId;
    return aid != null && aid == u.id;
  }

  Future<void> _confirmDelete(FeedPost p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Delete post?'),
        content: Text('Delete "${p.title}"? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _danger),
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await FeedApi.instance.remove(p.id);
      if (!mounted) return;
      setState(() => _posts.removeWhere((e) => e.id == p.id));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Post deleted')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed: $e'), backgroundColor: _danger),
      );
    }
  }

  // ───────────────────────── CREATE ─────────────────────────
  void _showCreatePost(BuildContext context) async {
    final titleCtrl = TextEditingController();
    final contentCtrl = TextEditingController();
    Uint8List? imageBytes;
    String? imageFileName;
    String? videoFileName;
    String? videoFilePath;   // actual disk path — streamed, not RAM-loaded
    VideoPlayerController? _videoController;

    Widget _videoPreview() => SizedBox.expand(
          child: Stack(
            children: [
              if (_videoController != null &&
                  _videoController!.value.isInitialized)
                AspectRatio(
                  aspectRatio: _videoController!.value.aspectRatio,
                  child: VideoPlayer(_videoController!),
                ),
              const Positioned.fill(
                child: Center(
                  child: Icon(Icons.play_circle_fill,
                      color: Colors.white70, size: 56),
                ),
              ),
            ],
          ),
        );
    const categories = ['Achievements', 'Events', 'Notices', 'Sports & Games'];
    String selectedCategory = categories.first;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => Dialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withOpacity(0.18),
                  blurRadius: 30,
                  offset: const Offset(0, 16),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  height: 40,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.primary, AppColors.primary],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Center(
                    child: Text('Create Post',
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 18,
                            letterSpacing: -.4)),
                  ),
                ),
                const SizedBox(height: 20),
                _field(
                  controller: titleCtrl,
                  hint: 'Post title',
                  maxLines: 1,
                ),
                const SizedBox(height: 14),
                _field(
                  controller: contentCtrl,
                  hint: 'Write something...',
                  maxLines: 4,
                ),
                const SizedBox(height: 14),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Category',
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary)),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: categories.map((c) {
                    final sel = selectedCategory == c;
                    return GestureDetector(
                      onTap: () => setLocal(() => selectedCategory = c),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: sel
                              ? AppColors.primary
                              : AppColors.surfaceAlt,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                              color: sel
                                  ? AppColors.primary
                                  : AppColors.border),
                        ),
                        child: Text(
                          c,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: sel
                                ? Colors.white
                                : AppColors.primary,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                // ── Media: image + video picker ─────────────────────
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 120,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceAlt,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: imageBytes == null
                                ? AppColors.border
                                : AppColors.primary,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (imageBytes == null)
                                const Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.add_a_photo_rounded,
                                        color: Color(0xFF9C8A90), size: 34),
                                    SizedBox(height: 8),
                                    Text('Image',
                                        style: TextStyle(
                                            color: Color(0xFF9C8A90),
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700)),
                                  ],
                                )
                              else
                                Image.memory(imageBytes!,
                                    fit: BoxFit.cover),
                              Positioned.fill(
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    onTap: () async {
                                      final picker = ImagePicker();
                                      final picked = await picker.pickImage(
                                        source: ImageSource.gallery,
                                        imageQuality: 70,
                                        maxWidth: 1200,
                                      );
                                      if (picked != null) {
                                        final bytes = await picked.readAsBytes();
                                        setLocal(() {
                                          imageBytes = bytes;
                                          imageFileName = picked.name;
                                          videoFilePath = null;
                                          videoFileName = null;
                                          _videoController?.dispose();
                                          _videoController = null;
                                        });
                                      }
                                    },
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Container(
                        height: 120,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceAlt,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: videoFilePath == null
                                ? AppColors.border
                                : AppColors.primary,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (videoFilePath == null)
                                const Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.videocam_rounded,
                                        color: Color(0xFF9C8A90), size: 34),
                                    SizedBox(height: 8),
                                    Text('Video',
                                        style: TextStyle(
                                            color: Color(0xFF9C8A90),
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700)),
                                  ],
                                )
                              else
                                _videoPreview(),
                              Positioned.fill(
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    onTap: () async {
                                      final picker = ImagePicker();
                                      final picked = await picker.pickVideo(
                                        source: ImageSource.gallery,
                                        maxDuration: const Duration(minutes: 5),
                                      );
                                      if (picked != null) {
                                        // Ensure the filename carries a valid
                                        // video extension so the backend's
                                        // fileFilter accepts it.
                                        final name = picked.name.toLowerCase();
                                        final ok = ['.mp4', '.mov', '.webm', '.mkv']
                                            .any(name.endsWith);
                                        final videoName = ok
                                            ? picked.name
                                            : '${picked.name}.mp4';
                                        setLocal(() {
                                          videoFilePath = picked.path;   // stream from disk
                                          videoFileName = videoName;
                                          imageBytes = null;
                                          imageFileName = null;
                                          _videoController?.dispose();
                                          _videoController =
                                              VideoPlayerController.file(
                                                  File(picked.path))
                                            ..initialize().then((_) {
                                              setLocal(() {});
                                            });
                                        });
                                      }
                                    },
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(ctx),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          side: const BorderSide(
                              color: AppColors.primary, width: 1.5),
                          backgroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: const Text('Cancel',
                            style: TextStyle(
                                fontWeight: FontWeight.w900, fontSize: 15)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: () async {
                          if (titleCtrl.text.trim().isEmpty) return;
                          try {
                            await FeedApi.instance.create(
                              title: titleCtrl.text.trim(),
                              content: contentCtrl.text.trim().isEmpty
                                  ? null
                                  : contentCtrl.text.trim(),
                              category: selectedCategory,
                              imageBytes: imageBytes,
                              imageFileName: imageFileName,
                              videoFile: videoFilePath != null
                                  ? File(videoFilePath!)
                                  : null,
                              videoFileName: videoFileName,
                            );
                            if (!mounted) return;
                            Navigator.pop(ctx);
                            _refresh();
                          } catch (e) {
                            if (!mounted) return;
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(
                                  content: Text('Failed: $e'),
                                  backgroundColor:
                                      AppColors.primary),
                            );
                          }
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: const Text('Post',
                            style: TextStyle(
                                fontWeight: FontWeight.w900, fontSize: 15)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    _videoController?.dispose();
  }

  Widget _field({
    required TextEditingController controller,
    required String hint,
    required int maxLines,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        style: const TextStyle(fontSize: 14, color: Color(0xFF24151B)),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: Color(0xFF9C8A90), fontSize: 14),
          border: InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          alignLabelWithHint: true,
        ),
      ),
    );
  }
}

// Shimmer skeleton shown during the initial load.
class _StateBoxLoader extends StatelessWidget {
  const _StateBoxLoader();

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: const Color(0xFFEDEFF6),
      highlightColor: const Color(0xFFF7F8FC),
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(_s16, _s8, _s16, 96),
        itemCount: 5,
        itemBuilder: (_, __) => Container(
          margin: const EdgeInsets.only(bottom: _s16),
          padding: const EdgeInsets.all(_s16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(_rCard),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                _box(48, 48, 24),
                const SizedBox(width: _s12),
                Expanded(child: _box(140, 14, 7)),
              ]),
              const SizedBox(height: _s12),
              _box(double.infinity, 16, 6),
              const SizedBox(height: _s8),
              _box(double.infinity, 12, 6),
              const SizedBox(height: _s8),
              _box(220, 12, 6),
            ],
          ),
        ),
      ),
    );
  }

  Widget _box(double w, double h, double r) => Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(r),
        ),
      );
}

// ═════════════════════════════════════════════════════════════
//  POST CARD — renders only real backend data.
// ═════════════════════════════════════════════════════════════
class _PostCard extends StatefulWidget {
  final FeedPost post;
  final String timeText;
  final bool canDelete;
  final VoidCallback? onDelete;
  final VoidCallback? onReload;
  final String currentUserName;
  const _PostCard({
    required this.post,
    required this.timeText,
    this.canDelete = false,
    this.onDelete,
    this.onReload,
    this.currentUserName = 'You',
  });

  @override
  State<_PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<_PostCard> {
  bool _liked = false;
  bool _reposted = false;
  bool _isFollowing = false;
  bool _followBusy = false;
  int _clapCount = 0;
  int _repostCount = 0;
  int _commentCount = 0;

  @override
  void initState() {
    super.initState();
    _liked = widget.post.clapped;
    _reposted = widget.post.reposted;
    _isFollowing = widget.post.isFollowing;
    _clapCount = widget.post.clapCount;
    _repostCount = widget.post.repostCount;
    _commentCount = widget.post.commentCount;
  }

  @override
  void didUpdateWidget(covariant _PostCard old) {
    super.didUpdateWidget(old);
    // Resync counters when the parent rebuilds with fresh server data
    // (e.g. after returning from the detail page or a refresh).
    if (old.post.id != widget.post.id) {
      _liked = widget.post.clapped;
      _reposted = widget.post.reposted;
      _isFollowing = widget.post.isFollowing;
      _clapCount = widget.post.clapCount;
      _repostCount = widget.post.repostCount;
      _commentCount = widget.post.commentCount;
    } else {
      if (old.post.clapCount != widget.post.clapCount) {
        _clapCount = widget.post.clapCount;
        _liked = widget.post.clapped;
      }
      if (old.post.repostCount != widget.post.repostCount) {
        _repostCount = widget.post.repostCount;
        _reposted = widget.post.reposted;
      }
      if (old.post.isFollowing != widget.post.isFollowing) {
        _isFollowing = widget.post.isFollowing;
      }
      if (old.post.commentCount != widget.post.commentCount) {
        _commentCount = widget.post.commentCount;
      }
    }
  }

  @override
  void dispose() {
    super.dispose();
  }

  String _imageUrl(String path) {
    if (path.startsWith('http') || path.startsWith('data:')) return path;
    final origin = widget.post.source == 'SCHOOL'
        ? CommunityClient.origin
        : DioClient.origin;
    return '$origin$path';
  }

  Widget _postImage(String path, {required double height}) {
    final url = _imageUrl(path);
    if (url.toLowerCase().startsWith('data:image/')) {
      try {
        return Image.memory(
          base64Decode(url.split(',').last),
          fit: BoxFit.cover,
          width: double.infinity,
          height: height,
          errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_rounded),
        );
      } catch (_) {
        return const Icon(Icons.broken_image_rounded);
      }
    }
    return CachedImage(url, fit: BoxFit.cover, width: double.infinity, height: height);
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty);
    if (parts.isEmpty) return 'C';
    final letters = parts.take(2).map((e) => e[0]).join();
    return letters.toUpperCase();
  }

  Future<void> _toggleFollow() async {
    final authorId = widget.post.author?.id;
    if (_followBusy || authorId == null || authorId.isEmpty) return;
    final next = !_isFollowing;
    setState(() {
      _followBusy = true;
      _isFollowing = next;
    });
    try {
      final result = await FeedApi.instance.follow(authorId, next);
      if (mounted) {
        setState(() => _isFollowing = result['isFollowing'] == true);
      }
    } catch (error) {
      if (mounted) {
        setState(() => _isFollowing = !next);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not ${next ? 'follow' : 'unfollow'} member: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _followBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.post;
    final collegeName = (p.collegeName?.isNotEmpty ?? false)
        ? p.collegeName!
        : (p.author?.name ?? 'College');
    // Primary identity = who posted (college name for college-admin posts).
    final hasAuthor = p.author != null && p.author!.name.isNotEmpty;
    final posterName = hasAuthor ? p.author!.name : collegeName;
    final showCollegeLine = collegeName.isNotEmpty && collegeName != posterName;
    final avatarUrl = p.author?.avatarUrl;

    return Container(
      padding: const EdgeInsets.all(_s16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(_rCard),
        border: Border.all(color: const Color(0xFFEDEFF6)),
        boxShadow: [
          BoxShadow(
              color: const Color(0xFF1E293B).withOpacity(.07),
              blurRadius: 26,
              offset: const Offset(0, 12)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Author / college header (real)
          Row(
            children: [
              GestureDetector(
                onTap: p.author?.id.isNotEmpty == true
                    ? () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) =>
                                  ProfilePage(userId: p.author!.id)),
                        )
                    : null,
                child: Container(
                  width: 48,
                  height: 48,
                  padding: const EdgeInsets.all(2.5),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [_gold, _goldDeep],
                    ),
                  ),
                  child: Container(
                    decoration: const BoxDecoration(
                        color: Colors.white, shape: BoxShape.circle),
                    clipBehavior: Clip.antiAlias,
                    child: (avatarUrl != null && avatarUrl.isNotEmpty)
                        ? CachedImage(_imageUrl(avatarUrl),
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                _avatarFallback(collegeName))
                        : _avatarFallback(collegeName),
                  ),
                ),
              ),
              const SizedBox(width: _s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                              onTap: p.author?.id.isNotEmpty == true
                                  ? () => Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                            builder: (_) => ProfilePage(
                                                userId: p.author!.id)),
                                      )
                                  : null,
                            child: Text(posterName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 16,
                                    color: _ink,
                                    letterSpacing: -.2)),
                          ),
                        ),
                        if (p.collegeName != null &&
                            p.collegeName!.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          Icon(Icons.verified_rounded,
                              size: 18, color: AppColors.primary),
                        ],
                      ],
                    ),
                    const SizedBox(height: _s4),
                    Row(
                      children: [
                        if (showCollegeLine) ...[
                          Flexible(
                            child: Text(collegeName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 11.5,
                                    color: _muted,
                                    fontWeight: FontWeight.w600)),
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 6),
                            child: Icon(Icons.circle, size: 3, color: _muted),
                          ),
                        ],
                        Text(widget.timeText,
                            style: const TextStyle(
                                fontSize: 11.5,
                                color: _muted,
                                fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ],
                ),
              ),
              if (widget.canDelete) ...[
                const SizedBox(width: _s8),
                Tooltip(
                  message: 'Delete post',
                  child: Semantics(
                    button: true,
                    label: 'Delete post',
                    child: GestureDetector(
                      onTap: widget.onDelete,
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: _danger.withOpacity(.08),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.delete_outline_rounded,
                            color: _danger, size: 20),
                      ),
                    ),
                  ),
                ),
              ],
              if (!p.isMe && p.author?.id.isNotEmpty == true) ...[
                const SizedBox(width: _s8),
                OutlinedButton(
                  onPressed: _followBusy ? null : _toggleFollow,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _isFollowing ? _muted : AppColors.primary,
                    side: BorderSide(
                      color: _isFollowing ? _line : AppColors.primary,
                    ),
                    minimumSize: const Size(76, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    visualDensity: VisualDensity.compact,
                  ),
                  child: _followBusy
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          _isFollowing ? 'Following' : 'Follow',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                ),
              ],
            ],
          ),

          // Breaking strip (real)
          if (p.isBreaking) ...[
            const SizedBox(height: _s12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(_s12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF1F1),
                borderRadius: BorderRadius.circular(_rCtrl),
                border: Border.all(color: const Color(0xFFFFD9D9)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: _danger,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.bolt_rounded, size: 12, color: Colors.white),
                        SizedBox(width: 2),
                        Text('BREAKING',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                letterSpacing: .6)),
                      ],
                    ),
                  ),
                  const SizedBox(width: _s8),
                  Expanded(
                    child: Text(p.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 13,
                            height: 1.35,
                            fontWeight: FontWeight.w700,
                            color: _ink)),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: _s12),

          // Cover image (real) — full-width, fixed height, cover-cropped.
          if (p.imageUrl != null && p.imageUrl!.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(_rInner),
              child: SizedBox(
                width: double.infinity,
                height: 200,
                child: _postImage(
                  p.imageUrl!,
                  height: 200,
                ),
              ),
            ),
            const SizedBox(height: _s12),
          ],

          // Inline playback so School videos are visible from the shared feed.
          if (p.videoUrl != null && p.videoUrl!.isNotEmpty) ...[
            _FeedVideoPlayer(url: _imageUrl(p.videoUrl!)),
            const SizedBox(height: _s12),
          ],

          // Title (real)
          Text(
            p.title,
            style: const TextStyle(
              color: _ink,
              fontWeight: FontWeight.w900,
              fontSize: 17,
              height: 1.3,
              letterSpacing: -.2,
            ),
          ),

          // Content (real)
          if (p.content != null && p.content!.trim().isNotEmpty) ...[
            const SizedBox(height: _s8),
            Text(
              p.content!,
              style: const TextStyle(
                  color: _muted,
                  fontSize: 13.5,
                  height: 1.5,
                  fontWeight: FontWeight.w500),
            ),
          ],

          const SizedBox(height: _s12),
          _actionBar(),

          const SizedBox(height: _s16),
          const Divider(color: Color(0xFFEDEFF6), height: 1),
          const SizedBox(height: _s12),

          // Footer: published date + Share (real)
          Row(
            children: [
              const Icon(Icons.schedule_rounded, size: 14, color: _muted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  DateFormat('EEE, dd MMM yyyy · hh:mm a')
                      .format(p.publishedAt),
                  style: const TextStyle(
                      fontSize: 11.5,
                      color: _muted,
                      fontWeight: FontWeight.w600),
                ),
              ),
              TextButton.icon(
                onPressed: () => Share.share(
                    '${p.title}${p.content != null ? "\n\n${p.content}" : ""}\n\n${DioClient.origin}/feed/${p.id}',
                    subject: p.title),
                icon: Icon(Icons.ios_share_rounded,
                    size: 16, color: AppColors.primary),
                label: const Text('Share',
                    style: TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Like · Retweet (with name) · Comment — local UI interactions.
  Widget _actionBar() {
    return Row(
      children: [
        Expanded(
          child: _actionItem(
            icon: AnimatedScale(
              scale: _liked ? 1.15 : 1.0,
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutBack,
              child: Opacity(
                opacity: _liked ? 1 : .55,
                child: const Text('👏', style: TextStyle(fontSize: 19)),
              ),
            ),
            label: _clapCount > 0 ? '$_clapCount' : 'Clap',
            active: _liked,
            activeColor: _danger,
            onTap: () async {
              final on = !_liked;
              setState(() {
                _liked = on;
                _clapCount = (_clapCount + (on ? 1 : -1)).clamp(0, 1 << 30);
              });
              try {
                final r = await FeedApi.instance.clap(widget.post.id, on,
                    source: widget.post.source);
                if (mounted) {
                  setState(() => _clapCount =
                      (r['clapCount'] as num?)?.toInt() ?? _clapCount);
                }
              } catch (_) {}
            },
          ),
        ),
        const SizedBox(width: _s8),
        Expanded(
          child: _actionItem(
            icon: Icon(Icons.autorenew_rounded,
                size: 20,
                color: _reposted ? AppColors.success : _muted),
            label: _repostCount > 0 ? '$_repostCount' : 'Circulate',
            active: _reposted,
            activeColor: AppColors.success,
            onTap: () async {
              final on = !_reposted;
              setState(() {
                _reposted = on;
                _repostCount = (_repostCount + (on ? 1 : -1)).clamp(0, 1 << 30);
              });
              try {
                final r = await FeedApi.instance.repost(widget.post.id, on,
                    source: widget.post.source);
                if (mounted) {
                  setState(() => _repostCount =
                      (r['repostCount'] as num?)?.toInt() ?? _repostCount);
                }
              } catch (_) {}
            },
          ),
        ),
        const SizedBox(width: _s8),
        Expanded(
          child: _actionItem(
            icon: const Icon(Icons.chat_bubble_outline_rounded,
                size: 20, color: _muted),
            label: _commentCount > 0 ? '$_commentCount' : 'Comment',
            active: false,
            activeColor: AppColors.primary,
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => PostDetailPage(post: widget.post)),
              );
              // Counts may have changed in the detail view — refresh.
              if (mounted) widget.onReload?.call();
            },
          ),
        ),
      ],
    );
  }

  Widget _actionItem({
    required Widget icon,
    required String label,
    required bool active,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: active
              ? activeColor.withOpacity(.10)
              : const Color(0xFFF6F7FB),
          borderRadius: BorderRadius.circular(_rCtrl),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            icon,
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: active ? activeColor : _ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _avatarFallback(String name) => Center(
        child: Text(_initials(name),
            style: TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w900,
                fontSize: 15)),
      );
}

class _FeedVideoPlayer extends StatefulWidget {
  final String url;
  const _FeedVideoPlayer({required this.url});

  @override
  State<_FeedVideoPlayer> createState() => _FeedVideoPlayerState();
}

class _FeedVideoPlayerState extends State<_FeedVideoPlayer> {
  VideoPlayerController? _controller;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  @override
  void didUpdateWidget(covariant _FeedVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _controller?.dispose();
      _controller = null;
      _failed = false;
      _initialize();
    }
  }

  Future<void> _initialize() async {
    try {
      final controller = VideoPlayerController.networkUrl(Uri.parse(widget.url));
      _controller = controller;
      await controller.initialize();
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(_rInner),
      child: SizedBox(
        width: double.infinity,
        height: 220,
        child: ColoredBox(
          color: Colors.black,
          child: _failed
              ? const Center(
                  child: Icon(Icons.videocam_off_rounded,
                      color: Colors.white70, size: 42),
                )
              : _controller == null || !_controller!.value.isInitialized
                  ? const Center(
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : GestureDetector(
                      onTap: () async {
                        final controller = _controller!;
                        if (controller.value.isPlaying) {
                          await controller.pause();
                        } else {
                          await controller.play();
                        }
                        if (mounted) setState(() {});
                      },
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Center(
                            child: AspectRatio(
                              aspectRatio: _controller!.value.aspectRatio,
                              child: VideoPlayer(_controller!),
                            ),
                          ),
                          if (!_controller!.value.isPlaying)
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: const BoxDecoration(
                                color: Colors.black54,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.play_arrow_rounded,
                                  color: Colors.white, size: 38),
                            ),
                        ],
                      ),
                    ),
        ),
      ),
    );
  }
}
