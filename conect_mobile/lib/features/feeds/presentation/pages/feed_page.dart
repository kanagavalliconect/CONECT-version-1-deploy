import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:file_saver/file_saver.dart';
import 'package:dio/dio.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../notifications/presentation/widgets/notification_bell.dart';
import '../../../../core/navigation/school_back_navigation.dart';
import '../../../../core/theme/theme_tokens.dart';
import '../../../../core/theme/super_admin_theme.dart';
import '../../../../shared/widgets/conect_card.dart';
import '../../data/models/post_model.dart';
import '../../data/services/download_notification_service.dart';
import '../services/school_feed_playback.dart';
import '../providers/feeds_provider.dart';
import '../widgets/follow_button.dart';
import '../widgets/comment_sheet.dart';
import '../widgets/clap_burst.dart';
import 'saved_posts_page.dart';

class FeedPage extends ConsumerStatefulWidget {
  const FeedPage({super.key});

  @override
  ConsumerState<FeedPage> createState() => _FeedPageState();
}

class _FeedPageState extends ConsumerState<FeedPage>
    with WidgetsBindingObserver {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  Timer? _autoRefreshTimer;
  bool _autoRefreshing = false;
  RouteInformationProvider? _routeInformationProvider;

  String _searchQuery = '';
  String _category = 'ALL';
  String _sourceFilter = 'ALL';
  bool _showScrollTop = false;
  bool _isRequestingMore = false;
  bool _isSchoolCampusUser = false;

  static const _categories = [
    'ALL',
    'ACHIEVEMENTS',
    'EVENTS',
    'SPORTS',
    'ACADEMIC',
    'NOTICES',
    'STEM',
    'MUSIC_DANCE',
  ];

  @override
  void initState() {
    super.initState();
    _updateSchoolCampusScope();
    WidgetsBinding.instance.addObserver(this);
    SchoolBackNavigationScope.drawerOpen
        .addListener(_handleSchoolDrawerChanged);
    final lifecycleState = WidgetsBinding.instance.lifecycleState;
    SchoolFeedPlayback.setPaused(
      'lifecycle',
      lifecycleState != null && lifecycleState != AppLifecycleState.resumed,
    );
    _handleSchoolDrawerChanged();
    _scrollController.addListener(_onScroll);
    if (!_isSchoolCampusUser) {
      _autoRefreshTimer = Timer.periodic(const Duration(seconds: 20), (_) {
        if (!mounted) return;
        final path =
            GoRouter.of(context).routeInformationProvider.value.uri.path;
        if (!mounted ||
            WidgetsBinding.instance.lifecycleState !=
                AppLifecycleState.resumed ||
            (path != '/feeds' && path != '/admin/super/feed') ||
            (_scrollController.hasClients &&
                _scrollController.position.pixels > 100)) {
          return;
        }

        final feedState = ref.read(feedsProvider).valueOrNull;
        if (feedState == null || feedState.isLoadingMore) return;
        unawaited(_refreshFeed(withFeedback: false));
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final provider = GoRouter.of(context).routeInformationProvider;
    if (identical(provider, _routeInformationProvider)) return;
    _routeInformationProvider?.removeListener(_handleRouteInformationChanged);
    _routeInformationProvider = provider;
    provider.addListener(_handleRouteInformationChanged);
    _handleRouteInformationChanged();
  }

  void _handleRouteInformationChanged() {
    final path = _routeInformationProvider?.value.uri.path;
    final isFeedRoute = path == '/feeds' || path == '/admin/super/feed';
    _VideoPlayerWidgetState.setFeedActive(
      isFeedRoute,
    );
    if (_isSchoolCampusUser) {
      SchoolFeedPlayback.setPaused('route', !isFeedRoute);
    }
  }

  void _handleSchoolDrawerChanged() {
    if (!_isSchoolCampusUser) return;
    SchoolFeedPlayback.setPaused(
      'drawer',
      SchoolBackNavigationScope.drawerOpen.value,
    );
  }

  void _updateSchoolCampusScope() {
    final user = ref.read(authProvider).user;
    final role = user?.role.toUpperCase() ?? '';
    _isSchoolCampusUser = user != null &&
        role != 'SUPER_ADMIN' &&
        !role.startsWith('COLLEGE_') &&
        user.institutionType.toUpperCase() != 'COLLEGE';
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_isSchoolCampusUser) return;
    SchoolFeedPlayback.setPaused(
      'lifecycle',
      state != AppLifecycleState.resumed,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    SchoolBackNavigationScope.drawerOpen
        .removeListener(_handleSchoolDrawerChanged);
    _autoRefreshTimer?.cancel();
    _routeInformationProvider?.removeListener(_handleRouteInformationChanged);
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();

    _searchController.dispose();
    if (_isSchoolCampusUser) {
      SchoolFeedPlayback.setPaused('route', true);
    }
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;

    final position = _scrollController.position;

    final shouldShow = position.pixels > 700;

    if (shouldShow != _showScrollTop && mounted) {
      setState(() => _showScrollTop = shouldShow);
    }

    // Load the next page before reaching the bottom.
    if (position.pixels >= position.maxScrollExtent - 500) {
      _loadMorePosts();
    }
  }

  Future<void> _loadMorePosts() async {
    if (_isRequestingMore || !mounted) return;

    final currentState = ref.read(feedsProvider).valueOrNull;

    if (currentState == null ||
        !currentState.hasMore ||
        currentState.isLoadingMore) {
      return;
    }

    _isRequestingMore = true;

    try {
      await ref.read(feedsProvider.notifier).loadMore();
    } catch (e) {
      debugPrint('Feed pagination error: $e');
    } finally {
      _isRequestingMore = false;
    }
  }

  void _scrollToTop() {
    if (!_scrollController.hasClients) return;

    HapticFeedback.lightImpact();

    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
    );
  }

  void _openCreatePost() {
    final user = ref.read(authProvider).user;

    if (user?.role.toUpperCase() == 'SUPER_ADMIN') {
      context.push('/admin/super/create-post');
    } else {
      context.push('/feeds/create');
    }
  }

  void _openComments(PostModel post) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CommentSheet(post: post),
    );
  }

  Future<void> _refreshFeed({bool withFeedback = true}) async {
    if (_autoRefreshing) return;
    _autoRefreshing = true;
    if (withFeedback) HapticFeedback.mediumImpact();

    try {
      _isRequestingMore = false;

      await ref.read(feedsProvider.notifier).refresh(
            category: _category,
            source: _sourceFilter == 'ALL' ? null : _sourceFilter,
          );
    } finally {
      _autoRefreshing = false;
    }
  }

  void _changeCategory(String category) {
    if (_category == category) return;

    HapticFeedback.selectionClick();

    setState(() {
      _category = category;
      _isRequestingMore = false;
    });

    ref.read(feedsProvider.notifier).refresh(
          category: category,
          source: _sourceFilter == 'ALL' ? null : _sourceFilter,
        );
  }

  void _changeSource(String source) {
    if (_sourceFilter == source) return;
    HapticFeedback.selectionClick();
    setState(() {
      _sourceFilter = source;
      _isRequestingMore = false;
    });
    ref.read(feedsProvider.notifier).refresh(
          category: _category,
          source: source == 'ALL' ? null : source,
        );
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final feedAsync = ref.watch(feedsProvider);
    final user = ref.watch(authProvider).user;
    final role = user?.role.toUpperCase() ?? '';
    final isSchoolFeed = user != null &&
        role != 'SUPER_ADMIN' &&
        !role.startsWith('COLLEGE_') &&
        user.institutionType.toUpperCase() != 'COLLEGE';
    _isSchoolCampusUser = isSchoolFeed;

    final canCreate = user != null &&
        const {
          'PUBLIC',
          'PARENT',
          'STUDENT',
          'TEACHER',
          'ADMIN',
          'SUPER_ADMIN',
        }.contains(user.role.toUpperCase());

    final isSuperAdmin = user?.role.toUpperCase() == 'SUPER_ADMIN';

    return Container(
      color: isSuperAdmin ? SuperAdminTheme.background : t.background,
      child: Stack(
        children: [
          RefreshIndicator(
              color: t.primary,
              onRefresh: _refreshFeed,
              child: CustomScrollView(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                cacheExtent: 450,
                slivers: [
                SliverAppBar(
              pinned: true,
                  elevation: 0,
                  scrolledUnderElevation: 0,
                  automaticallyImplyLeading: false,
                  leadingWidth: 0,
                  leading: const SizedBox.shrink(),
                  backgroundColor: t.header,
                  surfaceTintColor: Colors.transparent,
                  foregroundColor: Colors.white,
                  systemOverlayStyle: SystemUiOverlayStyle.light,
                  toolbarHeight: 64,
                  titleSpacing: 0,
                  title: LayoutBuilder(
                      builder: (context, constraints) {
                        final compact = constraints.maxWidth < 520;

                        Widget headerIcon(
                          IconData icon,
                          String tooltip, {
                          VoidCallback? onTap,
                          bool showBadge = false,
                        }) {
                          final size = compact ? 32.0 : 40.0;
                          return Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: compact ? 1 : 5,
                            ),
                            child: Tooltip(
                              message: tooltip,
                            child: Material(
                                color: Colors.white.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(12),
                                child: InkWell(
                                  onTap: onTap,
                                  borderRadius: BorderRadius.circular(12),
                                  child: SizedBox(
                                    width: size,
                                    height: size,
                                    child: Center(
                                      child: Stack(
                                        clipBehavior: Clip.none,
                                        children: [
                                          Icon(
                                            icon,
                                            color: Colors.white,
                                            size: compact ? 19 : 23,
                                          ),
                                          if (showBadge)
                                            Positioned(
                                              right: -9,
                                              top: -9,
                                              child: Container(
                                                width: 17,
                                                height: 17,
                                                decoration: const BoxDecoration(
                                                  color: Colors.white,
                                                  shape: BoxShape.circle,
                                                ),
                                                alignment: Alignment.center,
                                                child: const Text(
                                                  '2',
                                                  style: TextStyle(
                                                    color: Color(0xFF111B2D),
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }

                        final searchAction = headerIcon(
                          Icons.search_rounded,
                          'Search feed',
                          onTap: () => showModalBottomSheet<void>(
                            context: context,
                            isScrollControlled: true,
                            builder: (sheetContext) => SafeArea(
                              child: Padding(
                                padding: EdgeInsets.fromLTRB(
                                  16,
                                  20,
                                  16,
                                  MediaQuery.viewInsetsOf(sheetContext).bottom +
                                      16,
                                ),
                                child: _searchBar(t),
                              ),
                            ),
                          ),
                        );
                        final institutionFilterAction = headerIcon(
                          Icons.filter_list_rounded,
                          'Filter institutions',
                          onTap: () => _showInstitutionFilter(context),
                        );
                        final notificationAction = Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: compact ? 1 : 4,
                          ),
                          child: const NotificationBell(
                            iconColor: Colors.white,
                            buttonColor: Colors.transparent,
                          ),
                        );
                        final profileAction = headerIcon(
                          Icons.person_outline_rounded,
                          'Profile',
                          onTap: () => context.push('/profile'),
                        );
                        final createAction = canCreate && !isSuperAdmin
                            ? headerIcon(
                                Icons.add_rounded,
                                'Create post',
                                onTap: _openCreatePost,
                              )
                            : const SizedBox.shrink();
                      final brand = Column(
                          mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Campus Feed',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: compact ? 15 : 22,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  'Discover what is happening across your campus.',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: compact ? 10 : 13,
                                  ),
                                ),
                              ],
                        );

                        Widget menuAction(BuildContext drawerContext) =>
                            headerIcon(
                              Icons.menu_rounded,
                              'Open menu',
                              onTap: () =>
                                  Scaffold.of(drawerContext).openDrawer(),
                            );

                        return Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: compact ? 12 : 20,
                          ),
                          child: Row(
                            children: [
                              Builder(builder: menuAction),
                              SizedBox(width: compact ? 8 : 13),
                              Expanded(child: brand),
                              if (!compact)
                                headerIcon(
                                  Icons.sync_rounded,
                                  'Refresh feed',
                                  onTap: _refreshFeed,
                                ),
                              SizedBox(width: compact ? 2 : 8),
                              searchAction,
                              institutionFilterAction,
                              notificationAction,
                              profileAction,
                              createAction,
                            ],
                          ),
                        );
                      },
                    ),
              ),
                  feedAsync.when(
                    loading: () => SliverToBoxAdapter(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 680),
                          child: const Padding(
                            padding: EdgeInsets.all(16),
                            child: Column(
                              children: [
                                _FeedSkeletonCard(),
                                SizedBox(height: 14),
                                _FeedSkeletonCard(),
                                SizedBox(height: 14),
                                _FeedSkeletonCard(),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    error: (error, stackTrace) => SliverFillRemaining(
                      hasScrollBody: false,
                      child: _ErrorState(onRetry: _refreshFeed),
                    ),
                    data: (state) {
                      final filtered = _searchQuery.isEmpty
                          ? state.posts
                          : state.posts.where((post) {
                              return post.content
                                      .toLowerCase()
                                      .contains(_searchQuery) ||
                                  post.authorName
                                      .toLowerCase()
                                      .contains(_searchQuery) ||
                                  (post.hashtags ?? '')
                                      .toLowerCase()
                                      .contains(_searchQuery);
                            }).toList();

                      if (filtered.isEmpty) {
                        return SliverFillRemaining(
                          hasScrollBody: false,
                        child:
                            _EmptyState(searchActive: _searchQuery.isNotEmpty),
                        );
                      }

                      return SliverLayoutBuilder(
                        builder: (context, constraints) {
                          final width = constraints.crossAxisExtent;
                          final horizontalInset =
                              width > 712 ? (width - 680) / 2 : 16.0;
                          return SliverPadding(
                            padding: EdgeInsets.fromLTRB(
                              horizontalInset, 18, horizontalInset, 110),
                            sliver: SliverList(
                              delegate: SliverChildBuilderDelegate(
                                (context, index) {
                                  if (index == filtered.length) {
                                    return Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 24),
                                      child: Center(
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                          color: t.primary,
                                        ),
                                      ),
                                    );
                                  }
                                  final post = filtered[index];
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 14),
                                    child: _PostCard(
                                      post: post,
                                      scrollController: _scrollController,
                                    schoolOptimized: isSchoolFeed,
                                      onClap: () => ref
                                          .read(feedsProvider.notifier)
                                          .react(post.id, 'CLAP'),
                                      onComment: () => _openComments(post),
                                    ),
                                  );
                                },
                                childCount: filtered.length +
                                    (state.isLoadingMore ? 1 : 0),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ],
              ),
            ),
          // SCROLL TO TOP
          Positioned(
            right: 20,
            bottom: 24,
            child: AnimatedScale(
              scale: _showScrollTop ? 1 : 0,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutBack,
              child: IgnorePointer(
                ignoring: !_showScrollTop,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: _scrollToTop,
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: t.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: t.border),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.10),
                            blurRadius: 16,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.keyboard_arrow_up_rounded,
                        color: t.primary,
                        size: 28,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _searchBar(ThemeTokens t) {
    return TextField(
      controller: _searchController,
      onChanged: (value) {
        setState(() {
          _searchQuery = value.trim().toLowerCase();
        });
      },
      style: TextStyle(
        color: t.textPrimary,
        fontSize: 14,
      ),
      decoration: InputDecoration(
        hintText: 'Search posts, people, hashtags...',
        hintStyle: TextStyle(
          color: t.textMuted,
          fontSize: 13,
        ),
        prefixIcon: Icon(
          Icons.search_rounded,
          color: t.textMuted,
          size: 21,
        ),
        suffixIcon: _searchQuery.isNotEmpty
            ? IconButton(
                tooltip: 'Clear search',
                icon: Icon(
                  Icons.close_rounded,
                  color: t.textMuted,
                  size: 19,
                ),
                onPressed: () {
                  _searchController.clear();
                  setState(() => _searchQuery = '');
                },
              )
            : null,
        filled: true,
        fillColor: t.surface,
        contentPadding: const EdgeInsets.symmetric(
          vertical: 13,
          horizontal: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(
            color: t.accent,
            width: 1.5,
          ),
        ),
      ),
    );
  }

  Widget _categoryChips(ThemeTokens t, bool isSuperAdmin) {
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _categories.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, index) {
          final category = _categories[index];
          final isSelected = category == _category;

          return GestureDetector(
            onTap: () => _changeCategory(category),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              padding: const EdgeInsets.symmetric(
                horizontal: 15,
                vertical: 7,
              ),
              decoration: BoxDecoration(
                color:
                    isSelected ? Colors.white : Colors.white.withOpacity(0.10),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: isSelected
                      ? Colors.white
                      : Colors.white.withOpacity(0.28),
                ),
              ),
              child: Center(
                child: Text(
                  _label(category),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: isSelected
                        ? (isSuperAdmin
                            ? SuperAdminTheme.maroonPrimary
                            : t.primary)
                        : Colors.white,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _showInstitutionFilter(BuildContext context) async {
    const options = ['ALL', 'SCHOOL', 'COLLEGE'];
    final selected = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Filter institutions',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ),
            ),
            for (final option in options)
              ListTile(
                title: Text(option == 'ALL'
                    ? 'All Institutions'
                    : option[0] + option.substring(1).toLowerCase()),
                trailing: _sourceFilter == option
                    ? const Icon(Icons.check_rounded, color: Color(0xFF111B2D))
                    : null,
                onTap: () => Navigator.of(sheetContext).pop(option),
              ),
          ],
        ),
      ),
    );

    if (selected != null && mounted) _changeSource(selected);
  }

  static String _label(String category) {
    if (category == 'ALL') return 'All';

    return category
        .split('_')
        .map(
          (word) => word.isEmpty
              ? ''
              : word[0].toUpperCase() + word.substring(1).toLowerCase(),
        )
        .join(' ');
  }
}

class _HeaderActionButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _HeaderActionButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Colors.white.withOpacity(0.28),
              ),
            ),
            child: Icon(
              icon,
              color: Colors.white,
              size: 22,
            ),
          ),
        ),
      ),
    );
  }
}

// POST CARD

class _PostCard extends ConsumerStatefulWidget {
  final PostModel post;
  final ScrollController scrollController;
  final bool schoolOptimized;
  final VoidCallback onClap;
  final VoidCallback onComment;

  const _PostCard({
    required this.post,
    required this.scrollController,
    required this.schoolOptimized,
    required this.onClap,
    required this.onComment,
  });

  @override
  ConsumerState<_PostCard> createState() => _PostCardState();
}

class _PostCardState extends ConsumerState<_PostCard> {
  bool _expanded = false;
  bool _showBurst = false;
  Offset? _burstPosition;

  String get _postLink => kIsWeb
      ? Uri.base.replace(fragment: '/posts/${widget.post.id}').toString()
      : 'https://conect.app/#/posts/${widget.post.id}';

  void _showPostShareOptions() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Share post', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.share_outlined),
                title: const Text('Share with…'),
                subtitle: const Text('WhatsApp and other apps'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  Share.share(
                    '${widget.post.content.trim()}\n\n$_postLink',
                    subject: 'Shared from Conect',
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.link_rounded),
                title: const Text('Copy link'),
                onTap: () async {
                  Navigator.pop(sheetContext);
                  await Clipboard.setData(ClipboardData(text: _postLink));
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Post link copied')),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.download_outlined),
                title: const Text('Download post'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _downloadPost();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _downloadPost() async {
    final post = widget.post;
    try {
      final hasMedia = post.mediaUrl?.trim().isNotEmpty == true;
      final mediaUrl = hasMedia ? post.mediaUrl!.trim() : '';
      final isDataUrl = mediaUrl.toLowerCase().startsWith('data:');
      final mediaUri = hasMedia && !isDataUrl ? Uri.tryParse(mediaUrl) : null;
      final mediaPath = mediaUri?.path ?? '';
      final isVideo = RegExp(r'\.(mp4|mov|m4v|webm)$', caseSensitive: false)
          .hasMatch(mediaPath);
      var extension = hasMedia
          ? RegExp(r'\.([A-Za-z0-9]{2,5})$').firstMatch(mediaPath)?.group(1) ??
              (isVideo ? 'mp4' : 'jpg')
          : 'txt';
      late final Uint8List bytes;
      if (!hasMedia) {
        bytes = Uint8List.fromList(
          utf8.encode('${post.content}\n\n$_postLink'),
        );
      } else if (isDataUrl) {
        final data = UriData.parse(mediaUrl);
        bytes = data.contentAsBytes();
        final subtype = data.mimeType.split('/').last.split(';').first;
        if (subtype.isNotEmpty &&
            RegExp(r'^[A-Za-z0-9.+-]+$').hasMatch(subtype)) {
          extension = subtype == 'jpeg' ? 'jpg' : subtype.split('+').first;
        }
      } else {
        if (mediaUri == null || !mediaUri.hasAuthority) {
          throw const FormatException('The post media URL is invalid.');
        }
        final response = await Dio().get<List<int>>(
          mediaUri.toString(),
              options: Options(responseType: ResponseType.bytes),
        );
        final responseBytes = response.data;
        if (responseBytes == null) {
          throw StateError('The post file is empty');
        }
        bytes = Uint8List.fromList(responseBytes);
      }
      if (bytes.isEmpty) {
        throw StateError('The post file is empty');
      }
      final fileName =
          'conect_post_${post.id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')}';
      final mimeType = _downloadMimeType(extension);
      final savedPath = await FileSaver.instance.saveAs(
        name: fileName,
        bytes: bytes,
        fileExtension: extension.replaceAll(RegExp(r'[^A-Za-z0-9]'), ''),
        mimeType: mimeType,
        customMimeType:
            extension.toLowerCase() == 'mov' ? 'video/quicktime' : null,
      );
      if (savedPath == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Download canceled')),
          );
        }
        return;
      }
      await DownloadNotificationService.showComplete(fileName);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Post saved to your selected folder')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not download post: $error')),
        );
      }
    }
  }

  MimeType _downloadMimeType(String extension) {
    switch (extension.toLowerCase()) {
      case 'jpg':
      case 'jpeg':
        return MimeType.jpeg;
      case 'png':
        return MimeType.png;
      case 'gif':
        return MimeType.gif;
      case 'webp':
        return MimeType.webp;
      case 'heic':
        return MimeType.heic;
      case 'mp4':
      case 'm4v':
        return MimeType.mp4Video;
      case 'webm':
        return MimeType.webm;
      case 'avi':
        return MimeType.avi;
      case 'txt':
        return MimeType.text;
      case 'mov':
        return MimeType.custom;
      default:
        return MimeType.other;
    }
  }

  Future<void> _editOwnPost(ThemeTokens t) async {
    final post = widget.post;
    final titleController = TextEditingController(text: post.title ?? '');
    final contentController = TextEditingController(text: post.content);
    final hashtagsController = TextEditingController(text: post.hashtags ?? '');

    final shouldSave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Edit post'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: titleController,
                    maxLength: 120,
                    decoration: const InputDecoration(labelText: 'Title'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: contentController,
                    minLines: 4,
                    maxLines: 8,
                    maxLength: 2000,
                    onChanged: (_) => setDialogState(() {}),
                    decoration: const InputDecoration(labelText: 'Post text'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: hashtagsController,
                    decoration: const InputDecoration(
                      labelText: 'Hashtags',
                      hintText: '#campus #event',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: contentController.text.trim().isEmpty
                  ? null
                  : () => Navigator.pop(dialogContext, true),
              style: FilledButton.styleFrom(backgroundColor: t.primary),
              child: const Text('Save changes'),
            ),
          ],
        ),
      ),
    );

    if (shouldSave == true && mounted) {
      final saved = await ref.read(feedsProvider.notifier).updatePost(
            postId: post.id,
            content: contentController.text,
            title: titleController.text,
            category: post.category,
            hashtags: hashtagsController.text,
          );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(saved ? 'Post updated' : 'Could not update post'),
            backgroundColor: saved ? t.success : t.danger,
          ),
        );
      }
    }

    titleController.dispose();
    contentController.dispose();
    hashtagsController.dispose();
  }

  Future<void> _deleteOwnPost(ThemeTokens t) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete post?'),
        content: const Text('This will remove your post from the feed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: t.danger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (shouldDelete != true || !mounted) return;

    final deleted =
        await ref.read(feedsProvider.notifier).deletePost(widget.post.id);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(deleted ? 'Post deleted' : 'Could not delete post'),
          backgroundColor: deleted ? t.success : t.danger,
        ),
      );
    }
  }

  Future<void> _doubleTapClap() async {
    HapticFeedback.mediumImpact();

    setState(() => _showBurst = true);

    await Future.delayed(const Duration(milliseconds: 700));

    if (mounted) {
      setState(() => _showBurst = false);
    }

    if (widget.post.myReaction != 'CLAP') {
      widget.onClap();
    }
  }

  void _showReactionPicker(Offset globalPos) {
    HapticFeedback.selectionClick();

    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;

    showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        globalPos.dx,
        globalPos.dy - 60,
        overlay.size.width - globalPos.dx,
        overlay.size.height - globalPos.dy,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
      ),
      items: [
        PopupMenuItem<String>(
          enabled: false,
          padding: EdgeInsets.zero,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _reactionBtn('CLAP', '👏'),
              _reactionBtn('LIKE', '❤️'),
              _reactionBtn('CELEBRATE', '🎉'),
              _reactionBtn('INSIGHTFUL', '💡'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMedia(String url, ThemeTokens t) {
    final mediaUrl = url.trim();
    final mediaDecodeWidth = (MediaQuery.sizeOf(context).width *
            MediaQuery.devicePixelRatioOf(context))
        .round()
        .clamp(480, 1600)
        .toInt();
    final lower = mediaUrl.toLowerCase();
    final mediaPath = Uri.tryParse(mediaUrl)?.path.toLowerCase() ?? lower;

    final isVideo = lower.startsWith('data:video/') ||
        mediaPath.endsWith('.mp4') ||
        mediaPath.endsWith('.mov') ||
        mediaPath.endsWith('.webm') ||
        mediaPath.endsWith('.avi');

    if (isVideo) {
      return _VideoPlayerWidget(
        key: ValueKey(mediaUrl),
        url: mediaUrl,
        scrollController: widget.scrollController,
        schoolOptimized: widget.schoolOptimized,
      );
    }

    if (lower.startsWith('data:image/')) {
      try {
        return AspectRatio(
          aspectRatio: 16 / 9,
          child: Image.memory(
            base64Decode(mediaUrl.split(',').last),
            fit: BoxFit.cover,
            cacheWidth: mediaDecodeWidth,
            filterQuality: FilterQuality.low,
            errorBuilder: (_, __, ___) => _mediaError(t),
          ),
        );
      } catch (_) {
        return _mediaError(t);
      }
    }

    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Image.network(
        mediaUrl,
        fit: BoxFit.cover,
        cacheWidth: mediaDecodeWidth,
        filterQuality: FilterQuality.low,
        errorBuilder: (_, __, ___) => _mediaError(t),
      ),
    );
  }

  Widget _mediaError(ThemeTokens t) {
    return Container(
      color: t.surfaceAlt,
      child: Center(
        child: Icon(
          Icons.broken_image_outlined,
          color: t.textMuted,
          size: 34,
        ),
      ),
    );
  }

  Widget _reactionBtn(String type, String emoji) {
    return GestureDetector(
      onTap: () {
        Navigator.pop(context);
        HapticFeedback.lightImpact();

        ref.read(feedsProvider.notifier).react(
              widget.post.id,
              type,
            );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 4,
        ),
        child: Text(
          emoji,
          style: const TextStyle(fontSize: 30),
        ),
      ),
    );
  }

  Future<void> _toggleSave(ThemeTokens t) async {
    HapticFeedback.selectionClick();
    try {
      final isSaved =
          await ref.read(feedsProvider.notifier).toggleSave(widget.post.id);

      if (isSaved == null) {
        throw StateError('Could not update the saved post. Please try again.');
      }

      ref.invalidate(savedPostsProvider);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isSaved ? 'Saved to your collection' : 'Removed from saved',
          ),
          duration: const Duration(seconds: 1),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Save failed: $error'),
          backgroundColor: t.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final p = widget.post;

    final isLong = p.content.length > 220;

    final displayContent =
        _expanded || !isLong ? p.content : '${p.content.substring(0, 220)}...';

    return Stack(
      clipBehavior: Clip.none,
      children: [
        ConectCard(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 4,
                    height: 60,
                    decoration: BoxDecoration(
                      color: _categoryColor(p.category, t),
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(16),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
                      child: _authorRow(p, t),
                    ),
                  ),
                ],
              ),
              if (p.title != null && p.title!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _categoryColor(p.category, t).withOpacity(0.10),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Text(
                      p.title!.toUpperCase(),
                      style: TextStyle(
                        color: _categoryColor(p.category, t),
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                child: GestureDetector(
                  onDoubleTap: _doubleTapClap,
                  onDoubleTapDown: (details) {
                    _burstPosition = details.globalPosition;
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayContent,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.55,
                          color: t.textPrimary,
                        ),
                      ),
                      if (isLong)
                        GestureDetector(
                          onTap: () {
                            setState(() => _expanded = !_expanded);
                          },
                          child: Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              _expanded ? 'Show less' : 'Read more',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: t.primary,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (p.hashtags != null && p.hashtags!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 9, 18, 0),
                  child: Wrap(
                    spacing: 7,
                    runSpacing: 5,
                    children: p.hashtags!
                        .split(RegExp(r'\s+'))
                        .where((tag) => tag.isNotEmpty)
                        .map(
                          (tag) => GestureDetector(
                            onTap: () {
                              HapticFeedback.selectionClick();

                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Tag: $tag')),
                              );
                            },
                            child: Text(
                              tag,
                              style: TextStyle(
                                color: t.primary,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              if (p.mediaUrl != null && p.mediaUrl!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(13),
                    child: _buildMedia(p.mediaUrl!, t),
                  ),
                ),
              const SizedBox(height: 12),
              if (p.source == 'SCHOOL')
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: _ActionButton(
                          icon: '',
                          clapHands: true,
                          label: p.reactionsCount > 0
                              ? '${_reactionLabel(p.myReaction)} · ${p.reactionsCount}'
                              : 'Clap',
                          active: p.myReaction != null,
                          activeColor: t.primary,
                          onTap: widget.onClap,
                          onLongPress: _showReactionPicker,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: _ActionButton(
                          icon: '',
                          materialIcon: Icons.mode_comment_outlined,
                          label: p.commentsCount > 0
                              ? 'Comment · ${p.commentsCount}'
                              : 'Comment',
                          active: false,
                          activeColor: t.primary,
                          onTap: widget.onComment,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: _ActionButton(
                          icon: '',
                          circularIcon: true,
                          label: 'circulate',
                          active: false,
                          activeColor: t.primary,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            _showPostShareOptions();
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Tooltip(
                        message: p.isSaved ? 'Remove saved post' : 'Save post',
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => _toggleSave(t),
                            child: Padding(
                              padding: const EdgeInsets.all(7),
                              child: Icon(
                                p.isSaved
                                    ? Icons.bookmark_rounded
                                    : Icons.bookmark_border_rounded,
                                color: t.primary,
                                size: 23,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 3),
                    ],
                  ),
                ),
              if (p.source != 'SCHOOL')
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Row(
                    children: [
                      Icon(Icons.public_rounded, size: 16, color: t.textMuted),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'College post · follow the author to connect',
                          style: TextStyle(color: t.textMuted, fontSize: 11),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Share post',
                        onPressed: _showPostShareOptions,
                        icon: Icon(Icons.share_outlined,
                            color: t.primary, size: 19),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        if (_showBurst && _burstPosition != null)
          Positioned(
            left: _burstPosition!.dx - 40,
            top: _burstPosition!.dy - 40,
            child: const ClapBurst(),
          ),
      ],
    );
  }

  Widget _authorRow(PostModel p, ThemeTokens t) {
    final currentUser = ref.watch(authProvider).user;

    final isOwnPost = currentUser != null &&
        (currentUser.id == p.authorId ||
            p.authorId == 'SCHOOL:${currentUser.id}');

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: p.authorId.isEmpty
                ? null
                : () => context.push(
                      '/profile/${Uri.encodeComponent(p.authorId)}',
                    ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  _authorAvatar(p, t),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                p.authorName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                  color: t.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 5),
                            _roleBadge(p.authorRole, t),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${_roleLabel(p.authorRole)} · ${_timeAgo(p.createdAt)}'
                          '${p.readingTimeMinutes > 1 ? ' · ${p.readingTimeMinutes}m read' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: t.textMuted,
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (isOwnPost)
          PopupMenuButton<String>(
            tooltip: 'Post options',
            icon: Icon(Icons.more_vert, color: t.textMuted),
            onSelected: (action) {
              if (action == 'edit') _editOwnPost(t);
              if (action == 'delete') _deleteOwnPost(t);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'edit',
                child: ListTile(
                  leading: Icon(Icons.edit_outlined),
                  title: Text('Edit post'),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                ),
              ),
              PopupMenuItem(
                value: 'delete',
                child: ListTile(
                  leading: Icon(Icons.delete_outline, color: Colors.red),
                  title:
                      Text('Delete post', style: TextStyle(color: Colors.red)),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                ),
              ),
            ],
          )
        else if (p.authorId.isNotEmpty) ...[
          const SizedBox(width: 8),
          FollowButton(
            userId: p.authorId,
            currentUserId:
                currentUser == null ? null : 'SCHOOL:${currentUser.id}',
          ),
        ],
      ],
    );
  }

  Widget _authorAvatar(PostModel p, ThemeTokens t) {
    if (p.authorAvatarUrl != null && p.authorAvatarUrl!.isNotEmpty) {
      return CircleAvatar(
        radius: 20,
        backgroundColor: t.primary.withOpacity(0.1),
        backgroundImage: NetworkImage(p.authorAvatarUrl!),
      );
    }

    return CircleAvatar(
      radius: 20,
      backgroundColor: _roleColor(p.authorRole, t).withOpacity(0.13),
      child: Text(
        p.authorName.isNotEmpty ? p.authorName[0].toUpperCase() : '?',
        style: TextStyle(
          color: _roleColor(p.authorRole, t),
          fontWeight: FontWeight.w800,
          fontSize: 14,
        ),
      ),
    );
  }

  Widget _roleBadge(String role, ThemeTokens t) {
    final color = _roleColor(role, t);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.verified_outlined, size: 10, color: color),
          const SizedBox(width: 2),
          Text(
            _roleInitials(role),
            style: TextStyle(
              color: color,
              fontSize: 8,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }

  Color _roleColor(String role, ThemeTokens t) {
    return switch (role.toUpperCase()) {
      'TEACHER' => t.purple,
      'ADMIN' || 'SUPER_ADMIN' => t.orange,
      'PARENT' => t.accent,
      _ => t.success,
    };
  }

  String _roleInitials(String role) {
    return switch (role.toUpperCase()) {
      'TEACHER' => 'TCH',
      'ADMIN' || 'SUPER_ADMIN' => 'ADM',
      'PARENT' => 'PAR',
      _ => 'STU',
    };
  }

  String _roleLabel(String role) {
    return switch (role.toUpperCase()) {
      'TEACHER' => 'Teacher',
      'ADMIN' => 'Admin',
      'SUPER_ADMIN' => 'Super Admin',
      'PARENT' => 'Parent',
      'PUBLIC' => 'Public',
      _ => 'Student',
    };
  }

  Color _categoryColor(String category, ThemeTokens t) {
    return switch (category.toUpperCase()) {
      'ACHIEVEMENTS' => t.warning,
      'EVENTS' => t.accent,
      'SPORTS' => t.orange,
      'ACADEMIC' => t.purple,
      _ => t.primary,
    };
  }

  String _reactionLabel(String? reaction) {
    return switch (reaction) {
      'CLAP' => 'Clap',
      'LIKE' => 'Love',
      'CELEBRATE' => 'Celebrate',
      'INSIGHTFUL' => 'Insightful',
      _ => 'Clap',
    };
  }

  static String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);

    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7) return '${diff.inDays}d';

    return '${dt.day}/${dt.month}/${dt.year}';
  }
}

// VIDEO PLAYER

class _VideoPlayerWidget extends StatefulWidget {
  final String url;
  final ScrollController scrollController;
  final bool schoolOptimized;

  const _VideoPlayerWidget({
    super.key,
    required this.url,
    required this.scrollController,
    required this.schoolOptimized,
  });

  @override
  State<_VideoPlayerWidget> createState() => _VideoPlayerWidgetState();
}

class _VideoPlayerWidgetState extends State<_VideoPlayerWidget> {
  static _VideoPlayerWidgetState? _activeVideo;
  static final Set<_VideoPlayerWidgetState> _instances = {};
  static bool _isFeedActive = true;
  static Future<void> _playbackQueue = Future<void>.value();

  Timer? _scrollCheckTimer;
  Timer? _controlsHideTimer;
  late VideoPlayerController _ctrl;
  bool _controllerInitialized = false;
  bool _ready = false;
  bool _loading = false;
  bool _loadFailed = false;
  bool _playWhenReady = false;
  bool _forcePlayWhenReady = false;
  bool _userPaused = false;
  bool _lastPlaying = false;
  bool _wasBuffering = false;
  bool _showControls = true;
  bool _feedIsActive = true;
  bool _isMuted = false;

  @override
  void initState() {
    super.initState();
    _feedIsActive = _isFeedActive;
    _instances.add(this);
    widget.scrollController.addListener(_handleScroll);
    if (widget.schoolOptimized) {
      _isMuted = true;
      SchoolFeedPlayback.addListener(_handleSchoolFeedActiveChanged);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _handleScroll());
  }

  void _handleSchoolFeedActiveChanged(bool active) {
    if (!mounted || !widget.schoolOptimized) return;
    if (active) {
      _handleScroll();
    } else {
      _scrollCheckTimer?.cancel();
      _scrollCheckTimer = null;
      unawaited(_pauseForNavigation());
    }
  }

  bool get _canPlay =>
      _feedIsActive && (!widget.schoolOptimized || SchoolFeedPlayback.isActive);

  static void setFeedActive(bool active) {
    _isFeedActive = active;
    for (final video in _instances.toList()) {
      if (!video.mounted) continue;
      video._feedIsActive = active;
      if (active) {
        video._handleScroll();
      } else {
        video._scrollCheckTimer?.cancel();
        video._scrollCheckTimer = null;
        unawaited(video._pauseForNavigation());
      }
    }
  }

  Future<void> _initializeController({
    bool startPlaying = false,
    bool forcePlayback = false,
  }) async {
    if (_controllerInitialized ||
        !mounted ||
        !_isNearViewport() ||
        (widget.schoolOptimized && !_isVisibleEnough())) return;
    setState(() {
      _controllerInitialized = true;
      _loading = true;
      _loadFailed = false;
      _playWhenReady = startPlaying;
      _forcePlayWhenReady = forcePlayback;
    });
    _lastPlaying = false;
    try {
      final hlsSource = _cloudinaryHlsUri(widget.url);
      final sources = <Uri>[
        if (hlsSource != null) hlsSource,
        Uri.parse(widget.url),
      ];
      var initialized = false;

      for (final source in sources.toSet()) {
        final controller = VideoPlayerController.networkUrl(source);
        _ctrl = controller;
        controller.addListener(_handleControllerChange);
        try {
          final initialization = controller.initialize();
          if (widget.schoolOptimized) {
            await initialization.timeout(const Duration(seconds: 25));
          } else {
            await initialization;
          }
          if (!mounted) {
            controller
              ..removeListener(_handleControllerChange)
              ..dispose();
            return;
          }
          if (widget.schoolOptimized) {
            await controller.setVolume(_isMuted ? 0 : 1);
          }
          await controller.setLooping(true);
          initialized = true;
          break;
        } catch (_) {
          controller
            ..removeListener(_handleControllerChange)
            ..dispose();
          if (!mounted) return;
        }
      }

      if (!initialized) throw StateError('Could not initialize video stream');
      if (!mounted) return;
      setState(() {
        _ready = true;
        _loading = false;
      });
      if (widget.schoolOptimized && !_isNearViewport()) {
        _releaseController();
        return;
      }
      if (_playWhenReady && !_userPaused && _canPlay && _isVisibleEnough()) {
        await _activatePlayback(force: _forcePlayWhenReady);
      }
      _playWhenReady = false;
      _forcePlayWhenReady = false;
    } catch (_) {
      if (!mounted) return;
      _controllerInitialized = false;
      _playWhenReady = false;
      _forcePlayWhenReady = false;
      setState(() {
        _ready = false;
        _loading = false;
        _loadFailed = true;
      });
    }
  }

  @override
  void didUpdateWidget(covariant _VideoPlayerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollController != widget.scrollController) {
      oldWidget.scrollController.removeListener(_handleScroll);
      widget.scrollController.addListener(_handleScroll);
    }
    if (oldWidget.url != widget.url) {
      _controlsHideTimer?.cancel();
      if (_activeVideo == this) _activeVideo = null;
      if (_controllerInitialized) {
        _ctrl
          ..removeListener(_handleControllerChange)
          ..dispose();
      }
      _ready = false;
      _controllerInitialized = false;
      _loading = false;
      _loadFailed = false;
      _playWhenReady = false;
      _forcePlayWhenReady = false;
      _userPaused = false;
      _showControls = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _handleScroll());
    }
  }

  void _handleControllerChange() {
    final playing = _ctrl.value.isPlaying;
    final buffering = _ctrl.value.isBuffering;
    if ((playing != _lastPlaying || buffering != _wasBuffering) && mounted) {
      _lastPlaying = playing;
      _wasBuffering = buffering;
      _showControls = true;
      setState(() {});
      if (playing) {
        _scheduleControlsHide();
      } else {
        _controlsHideTimer?.cancel();
      }
    }
  }

  void _scheduleControlsHide() {
    _controlsHideTimer?.cancel();
    if (!_controllerInitialized || !_ctrl.value.isPlaying) return;
    _controlsHideTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted || !_ctrl.value.isPlaying) return;
      setState(() => _showControls = false);
    });
  }

  void _onVideoTap() {
    if (!_ready) {
      _togglePlayback();
      return;
    }
    if (!_showControls) setState(() => _showControls = true);
    _scheduleControlsHide();
  }

  void _handleScroll() {
    // Limit layout visibility checks to 12 per second during continuous scroll.
    if (_scrollCheckTimer?.isActive ?? false) return;
    _scrollCheckTimer = Timer(const Duration(milliseconds: 80), () {
      _scrollCheckTimer = null;
      if (!mounted) return;
      if (!_canPlay) {
        _pauseForNavigation();
        return;
      }
      if (_isVisibleEnough() && !_userPaused) {
        if (!_controllerInitialized) {
          _initializeController(startPlaying: true);
        } else if (_loading) {
          _playWhenReady = true;
        } else if (_ready) {
          _activatePlayback();
        }
      } else if (_activeVideo == this) {
        _pauseForNavigation();
      } else if (widget.schoolOptimized &&
          _controllerInitialized &&
          !_loading &&
          !_isNearViewport()) {
        _releaseController();
      } else if (!widget.schoolOptimized &&
          !_controllerInitialized &&
          !_loadFailed &&
          _isNearViewport()) {
        _initializeController();
      }
    });
  }

  bool _isNearViewport() {
    final videoObject = context.findRenderObject();
    if (videoObject is! RenderBox || !videoObject.attached) return false;
    if (!widget.scrollController.hasClients) return true;

    final viewportObject = widget
        .scrollController.position.context.storageContext
        .findRenderObject();
    if (viewportObject is! RenderBox || !viewportObject.attached) return true;

    final videoRect = videoObject.localToGlobal(Offset.zero) & videoObject.size;
    final viewportRect =
        viewportObject.localToGlobal(Offset.zero) & viewportObject.size;
    return videoRect.bottom >= viewportRect.top - 250 &&
        videoRect.top <= viewportRect.bottom + 250;
  }

  bool _isVisibleEnough() {
    final videoObject = context.findRenderObject();
    if (videoObject is! RenderBox || !videoObject.attached) return false;
    if (!widget.scrollController.hasClients) return true;

    final viewportObject = widget
        .scrollController.position.context.storageContext
        .findRenderObject();
    if (viewportObject is! RenderBox || !viewportObject.attached) return true;

    final videoRect = videoObject.localToGlobal(Offset.zero) & videoObject.size;
    final viewportRect =
        viewportObject.localToGlobal(Offset.zero) & viewportObject.size;
    final visibleRect = videoRect.intersect(viewportRect);
    if (visibleRect.isEmpty || videoRect.height <= 0) return false;
    return visibleRect.height / videoRect.height >=
        (widget.schoolOptimized ? 0.6 : 0.5);
  }

  double _distanceFromViewportCenter() {
    final videoObject = context.findRenderObject();
    if (videoObject is! RenderBox || !videoObject.attached) {
      return double.infinity;
    }
    if (!widget.scrollController.hasClients) return 0;

    final viewportObject = widget
        .scrollController.position.context.storageContext
        .findRenderObject();
    if (viewportObject is! RenderBox || !viewportObject.attached) {
      return double.infinity;
    }

    final videoCenter =
        videoObject.localToGlobal(Offset.zero).dy + videoObject.size.height / 2;
    final viewportCenter = viewportObject.localToGlobal(Offset.zero).dy +
        viewportObject.size.height / 2;
    return (videoCenter - viewportCenter).abs();
  }

  Future<void> _activatePlayback({bool force = false}) {
    if (!widget.schoolOptimized) {
      return _activatePlaybackImmediately(force: force);
    }

    final operation = _playbackQueue.then((_) async {
      if (!_canPlay || !_ready || !_isVisibleEnough() || _userPaused) return;

      final current = _activeVideo;
      if (current != null && current != this && current.mounted) {
        if (!force &&
            current._isVisibleEnough() &&
            current._distanceFromViewportCenter() <=
                _distanceFromViewportCenter()) {
          return;
        }
        await current._pauseImmediately();
      }

      if (!_canPlay || !_ready || !_isVisibleEnough() || _userPaused) return;
      _activeVideo = this;
      await _ctrl.play();
    });
    _playbackQueue = operation.catchError((Object _) {});
    return operation;
  }

  Future<void> _activatePlaybackImmediately({bool force = false}) async {
    if (!_canPlay || !_ready || !_isVisibleEnough()) return;

    final current = _activeVideo;
    if (current != null && current != this && current.mounted) {
      if (!force &&
          current._isVisibleEnough() &&
          current._distanceFromViewportCenter() <=
              _distanceFromViewportCenter()) {
        return;
      }
      await current._pauseImmediately();
    }

    _activeVideo = this;
    await _ctrl.play();
  }

  void _releaseController() {
    if (!_controllerInitialized || _loading) return;
    if (_activeVideo == this) _activeVideo = null;
    final controller = _ctrl;
    controller
      ..removeListener(_handleControllerChange)
      ..dispose();
    _controllerInitialized = false;
    _ready = false;
    _loading = false;
    _loadFailed = false;
    _playWhenReady = false;
    _forcePlayWhenReady = false;
    if (mounted) setState(() {});
  }

  Future<void> _toggleMute() async {
    if (!_controllerInitialized || !_ready) return;
    _isMuted = !_isMuted;
    await _ctrl.setVolume(_isMuted ? 0 : 1);
    if (mounted) setState(() {});
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int value) => value.toString().padLeft(2, '0');
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds.remainder(60);
    return '${twoDigits(minutes)}:${twoDigits(seconds)}';
  }

  Future<void> _pauseForNavigation() {
    if (!widget.schoolOptimized) return _pauseImmediately();
    final operation = _playbackQueue.then((_) => _pauseImmediately());
    _playbackQueue = operation.catchError((Object _) {});
    return operation;
  }

  Future<void> _pauseImmediately() async {
    if (_activeVideo == this) _activeVideo = null;
    if (_controllerInitialized && _ready && _ctrl.value.isPlaying) {
      await _ctrl.pause();
    }
  }

  Uri? _cloudinaryHlsUri(String rawUrl) {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null) return null;

    const uploadPath = '/video/upload/';
    final marker = uri.path.indexOf(uploadPath);
    if (marker < 0) return null;

    final transformStart = marker + uploadPath.length;
    final mediaPath = uri.path.substring(transformStart).replaceFirst(
          RegExp(r'\.(mp4|mov|webm|avi)$', caseSensitive: false),
          '.m3u8',
        );
    final hlsPath =
        '${uri.path.substring(0, transformStart)}sp_auto/$mediaPath';
    return uri.replace(path: hlsPath);
  }

  Future<void> _togglePlayback() async {
    if (!_controllerInitialized) {
      _userPaused = false;
      await _initializeController(startPlaying: true, forcePlayback: true);
      return;
    }
    if (!_ready) {
      if (_loading) {
        _userPaused = false;
        _playWhenReady = true;
        _forcePlayWhenReady = true;
      }
      return;
    }
    if (_ctrl.value.isPlaying) {
      _userPaused = true;
      await _pauseForNavigation();
    } else if (_isVisibleEnough()) {
      _userPaused = false;
      await _activatePlayback(force: true);
    }
  }

  @override
  void dispose() {
    _scrollCheckTimer?.cancel();
    _controlsHideTimer?.cancel();
    _instances.remove(this);
    widget.scrollController.removeListener(_handleScroll);
    if (widget.schoolOptimized) {
      SchoolFeedPlayback.removeListener(_handleSchoolFeedActiveChanged);
    }
    if (_activeVideo == this) _activeVideo = null;
    if (_controllerInitialized && (!widget.schoolOptimized || !_loading)) {
      _ctrl
        ..removeListener(_handleControllerChange)
        ..dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return AspectRatio(
        aspectRatio: 16 / 9,
        child: ColoredBox(
          color: Colors.black,
          child: Center(
            child: _loading
                ? const CircularProgressIndicator(color: Colors.white)
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton.filled(
                        tooltip: _loadFailed ? 'Retry video' : 'Play video',
                        onPressed: _togglePlayback,
                        icon: Icon(_loadFailed
                            ? Icons.refresh_rounded
                            : Icons.play_arrow_rounded),
                      ),
                      if (_loadFailed)
                        const Padding(
                          padding: EdgeInsets.only(top: 6),
                          child: Text('Video failed to load',
                              style: TextStyle(color: Colors.white70)),
                        ),
                    ],
                  ),
          ),
        ),
      );
    }

    final sourceAspectRatio = _ctrl.value.aspectRatio;
    final aspectRatio = widget.schoolOptimized &&
            sourceAspectRatio.isFinite &&
            sourceAspectRatio >= 0.4 &&
            sourceAspectRatio <= 2.5
        ? sourceAspectRatio
        : 16 / 9;
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Colors.black),
          ClipRect(
            child: FittedBox(
              fit: widget.schoolOptimized ? BoxFit.contain : BoxFit.cover,
              child: SizedBox(
                width: _ctrl.value.size.width,
                height: _ctrl.value.size.height,
                child: VideoPlayer(_ctrl),
              ),
            ),
          ),
          if (_ctrl.value.isBuffering)
            const Center(
              child: CircularProgressIndicator(color: Colors.white),
            ),
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _onVideoTap,
            ),
          ),
          if (_showControls) ...[
            Center(
              child: Material(
                color: Colors.black.withValues(alpha: 0.58),
                shape: const CircleBorder(),
                child: IconButton(
                  tooltip: _ctrl.value.isPlaying ? 'Pause video' : 'Play video',
                  onPressed: _togglePlayback,
                  icon: Icon(
                    _ctrl.value.isPlaying
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 36,
                  ),
                ),
              ),
            ),
            if (widget.schoolOptimized)
              Positioned(
                left: 8,
                right: 8,
                bottom: 8,
                child: ValueListenableBuilder<VideoPlayerValue>(
                  valueListenable: _ctrl,
                  builder: (context, value, _) => Row(
                    children: [
                      IconButton(
                        tooltip: _isMuted ? 'Unmute video' : 'Mute video',
                        visualDensity: VisualDensity.compact,
                        onPressed: _toggleMute,
                        icon: Icon(
                          _isMuted ? Icons.volume_off : Icons.volume_up,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        _formatDuration(value.position),
                        style:
                            const TextStyle(color: Colors.white, fontSize: 11),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: VideoProgressIndicator(
                          _ctrl,
                          allowScrubbing: true,
                          colors: const VideoProgressColors(
                            playedColor: Colors.white,
                            bufferedColor: Colors.white54,
                            backgroundColor: Colors.white24,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _formatDuration(value.duration),
                        style:
                            const TextStyle(color: Colors.white, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _ClapHandsIcon extends StatelessWidget {
  final bool filled;
  final Color color;

  const _ClapHandsIcon({required this.filled, required this.color});

  @override
  Widget build(BuildContext context) {
    return Icon(
      filled ? Icons.front_hand_rounded : Icons.front_hand_outlined,
      color: color,
      size: 21,
    );
  }
}

// POST ACTION BUTTON

class _ActionButton extends ConsumerStatefulWidget {
  final String icon;
  final IconData? materialIcon;
  final bool clapHands;
  final bool circularIcon;
  final String label;
  final bool active;
  final Color activeColor;
  final VoidCallback onTap;
  final void Function(Offset globalPos)? onLongPress;

  const _ActionButton({
    required this.icon,
    this.materialIcon,
    this.clapHands = false,
    required this.label,
    required this.active,
    required this.activeColor,
    required this.onTap,
    this.onLongPress,
    this.circularIcon = false,
  });

  @override
  ConsumerState<_ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends ConsumerState<_ActionButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      onLongPressStart: widget.onLongPress != null
          ? (details) {
              HapticFeedback.mediumImpact();
              widget.onLongPress!(details.globalPosition);
            }
          : null,
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1,
        duration: const Duration(milliseconds: 100),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 5),
          decoration: BoxDecoration(
            color: widget.active
                ? widget.activeColor.withOpacity(0.09)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.clapHands)
                _ClapHandsIcon(
                  filled: widget.active,
                  color: widget.activeColor,
                )
              else if (widget.circularIcon || widget.materialIcon != null)
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: widget.activeColor.withOpacity(0.08),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: widget.activeColor.withOpacity(0.25),
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    widget.circularIcon
                        ? Icons.sync_rounded
                        : widget.materialIcon!,
                    size: 16,
                    color: widget.activeColor,
                  ),
                )
              else
                Text(widget.icon, style: const TextStyle(fontSize: 16)),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: widget.active ? widget.activeColor : t.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// FEED SKELETON

class _FeedSkeletonCard extends ConsumerWidget {
  const _FeedSkeletonCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);

    return ConectCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _shimmer(t, 40, circle: true),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _shimmer(t, 120, h: 12),
                  const SizedBox(height: 6),
                  _shimmer(t, 80, h: 10),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          _shimmer(t, double.infinity, h: 12),
          const SizedBox(height: 6),
          _shimmer(t, double.infinity, h: 12),
          const SizedBox(height: 6),
          _shimmer(t, 180, h: 12),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _shimmer(t, double.infinity, h: 32)),
              const SizedBox(width: 8),
              Expanded(child: _shimmer(t, double.infinity, h: 32)),
              const SizedBox(width: 8),
              Expanded(child: _shimmer(t, double.infinity, h: 32)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _shimmer(
    ThemeTokens t,
    double width, {
    double h = 16,
    bool circle = false,
  }) {
    return Container(
      width: width,
      height: h,
      decoration: BoxDecoration(
        color: t.surfaceAlt,
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular(6),
      ),
    );
  }
}

// EMPTY STATE

class _EmptyState extends ConsumerWidget {
  final bool searchActive;

  const _EmptyState({required this.searchActive});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: t.primary.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(
                searchActive
                    ? Icons.search_off_rounded
                    : Icons.dynamic_feed_outlined,
                size: 48,
                color: t.primary,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              searchActive ? 'No matches found' : 'No posts yet',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: t.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              searchActive
                  ? 'Try a different search term'
                  : 'Posts from your campus will appear here',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: t.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ERROR STATE

class _ErrorState extends ConsumerWidget {
  final VoidCallback onRetry;

  const _ErrorState({required this.onRetry});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: t.danger.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.error_outline_rounded,
                size: 42,
                color: t.danger,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Could not load feed',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: t.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Check your connection and try again',
              style: TextStyle(
                fontSize: 13,
                color: t.textMuted,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
