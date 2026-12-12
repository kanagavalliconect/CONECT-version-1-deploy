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
import '../../../../core/theme/theme_tokens.dart';
import '../../../../core/theme/super_admin_theme.dart';
import '../../../../shared/widgets/conect_card.dart';
import '../../data/models/post_model.dart';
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

class _FeedPageState extends ConsumerState<FeedPage> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  Timer? _autoRefreshTimer;
  bool _autoRefreshing = false;

  String _searchQuery = '';
  String _category = 'ALL';
  String _sourceFilter = 'ALL';
  bool _showScrollTop = false;
  bool _isRequestingMore = false;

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
    _scrollController.addListener(_onScroll);
    _autoRefreshTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (!mounted) return;
      final path = GoRouter.of(context).routeInformationProvider.value.uri.path;
      if (!mounted ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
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

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();

    _searchController.dispose();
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
          SafeArea(
            bottom: false,
            child: RefreshIndicator(
              color: t.primary,
              onRefresh: _refreshFeed,
              child: CustomScrollView(
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                cacheExtent: 450,
                slivers: [
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: _PinnedFeedHeaderDelegate(
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(
                          20,
                          22,
                          20,
                          28,
                        ),
                        decoration: BoxDecoration(
                          color: t.primary,
                          borderRadius: const BorderRadius.vertical(
                            bottom: Radius.circular(30),
                          ),
                        ),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 680),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Builder(
                                      builder: (ctx) {
                                        return _HeaderActionButton(
                                          icon: Icons.menu_rounded,
                                          tooltip: 'Open menu',
                                          onTap: () {
                                            HapticFeedback.selectionClick();
                                            Scaffold.of(ctx).openDrawer();
                                          },
                                        );
                                      },
                                    ),
                                    const SizedBox(width: 13),
                                    const Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Campus Feed',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 21,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: -0.5,
                                            ),
                                          ),
                                          SizedBox(height: 4),
                                          Text(
                                            'Discover what is happening across your campus',
                                            maxLines: 2,
                                            style: TextStyle(
                                              color: Colors.white70,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Tooltip(
                                      message: 'Refresh feed',
                                      child: Material(
                                        color: Colors.white.withOpacity(0.12),
                                        shape: CircleBorder(
                                          side: BorderSide(
                                            color:
                                                Colors.white.withOpacity(0.28),
                                          ),
                                        ),
                                        child: InkWell(
                                          customBorder: const CircleBorder(),
                                          onTap: () {
                                            HapticFeedback.selectionClick();
                                            _refreshFeed();
                                          },
                                          child: const SizedBox.square(
                                            dimension: 42,
                                            child: Center(
                                              child: Icon(
                                                Icons.sync_rounded,
                                                color: Colors.white,
                                                size: 21,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    if (canCreate && !isSuperAdmin)
                                      _HeaderActionButton(
                                        icon: Icons.add_rounded,
                                        tooltip: 'Create post',
                                        onTap: _openCreatePost,
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 22),
                                _searchBar(t),
                                const SizedBox(height: 16),
                                _institutionChips(),
                                const SizedBox(height: 12),
                                _categoryChips(t, isSuperAdmin),
                              ],
                            ),
                          ),
                        ),
                      ),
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
                          child: _EmptyState(
                              searchActive: _searchQuery.isNotEmpty),
                        );
                      }

                      return SliverLayoutBuilder(
                        builder: (context, constraints) {
                          final width = constraints.crossAxisExtent;
                          final horizontalInset =
                              width > 712 ? (width - 680) / 2 : 16.0;
                          return SliverPadding(
                            padding: EdgeInsets.fromLTRB(
                                horizontalInset, 18, horizontalInset, 120),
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

  Widget _institutionChips() {
    const options = ['ALL', 'SCHOOL', 'COLLEGE'];
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: options.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final option = options[index];
          final selected = _sourceFilter == option;
          final chipBackground = selected
              ? SuperAdminTheme.maroonDark
              : SuperAdminTheme.maroonLight;
          return ChoiceChip(
            label: Text(option == 'ALL'
                ? 'All institutions'
                : option[0] + option.substring(1).toLowerCase()),
            selected: selected,
            showCheckmark: false,
            selectedColor: chipBackground,
            backgroundColor: chipBackground,
            side: BorderSide(
              color: Colors.white.withOpacity(selected ? 0.85 : 0.35),
            ),
            labelStyle: TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
            onSelected: (_) => _changeSource(option),
          );
        },
      ),
    );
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

// HEADER ACTION BUTTON

class _PinnedFeedHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  static const double _height = 280;

  const _PinnedFeedHeaderDelegate({required this.child});

  @override
  double get minExtent => _height;

  @override
  double get maxExtent => _height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) =>
      child;

  @override
  bool shouldRebuild(covariant _PinnedFeedHeaderDelegate oldDelegate) => true;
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
  final VoidCallback onClap;
  final VoidCallback onComment;

  const _PostCard({
    required this.post,
    required this.scrollController,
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
      final mediaPath =
          hasMedia ? Uri.tryParse(post.mediaUrl!)?.path ?? '' : '';
      final isVideo = RegExp(r'\.(mp4|mov|m4v|webm)$', caseSensitive: false)
          .hasMatch(mediaPath);
      final extension = hasMedia
          ? RegExp(r'\.([A-Za-z0-9]{2,5})$').firstMatch(mediaPath)?.group(1) ??
              (isVideo ? 'mp4' : 'jpg')
          : 'txt';
      final bytes = hasMedia
          ? (await Dio().get<List<int>>(
              post.mediaUrl!,
              options: Options(responseType: ResponseType.bytes),
            ))
              .data
          : Uint8List.fromList(utf8.encode(
              '${post.content}\n\n$_postLink',
            ));
      if (bytes == null || bytes.isEmpty) {
        throw StateError('The post file is empty');
      }
      await FileSaver.instance.saveFile(
        name: 'conect_post_${post.id}',
        bytes: Uint8List.fromList(bytes),
        fileExtension: extension,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Post downloaded')),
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

  const _VideoPlayerWidget({
    super.key,
    required this.url,
    required this.scrollController,
  });

  @override
  State<_VideoPlayerWidget> createState() => _VideoPlayerWidgetState();
}

class _VideoPlayerWidgetState extends State<_VideoPlayerWidget> {
  Timer? _scrollCheckTimer;
  Timer? _controlsHideTimer;
  late VideoPlayerController _ctrl;
  bool _controllerInitialized = false;
  bool _ready = false;
  bool _loading = false;
  bool _loadFailed = false;
  bool _lastPlaying = false;
  bool _showControls = true;

  @override
  void initState() {
    super.initState();
  }

  Future<void> _initializeController() async {
    if (_controllerInitialized || !mounted || !_isVisibleEnough()) return;
    setState(() {
      _controllerInitialized = true;
      _loading = true;
      _loadFailed = false;
    });
    _lastPlaying = false;
    _ctrl = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _ctrl.addListener(_handleControllerChange);
    widget.scrollController.addListener(_handleScroll);
    try {
      await _ctrl.initialize();
      await _ctrl.setLooping(true);
      if (!mounted) return;
      setState(() {
        _ready = true;
        _loading = false;
      });
      await _ctrl.play();
      _pauseIfOffscreen();
    } catch (_) {
      if (!mounted) return;
      widget.scrollController.removeListener(_handleScroll);
      _ctrl
        ..removeListener(_handleControllerChange)
        ..dispose();
      _controllerInitialized = false;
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
      if (_controllerInitialized) {
        oldWidget.scrollController.removeListener(_handleScroll);
        widget.scrollController.addListener(_handleScroll);
      }
    }
    if (oldWidget.url != widget.url) {
      _controlsHideTimer?.cancel();
      if (_controllerInitialized) {
        oldWidget.scrollController.removeListener(_handleScroll);
        _ctrl
          ..removeListener(_handleControllerChange)
          ..dispose();
      }
      _ready = false;
      _controllerInitialized = false;
      _loading = false;
      _loadFailed = false;
      _showControls = true;
    }
  }

  void _handleControllerChange() {
    final playing = _ctrl.value.isPlaying;
    if (playing != _lastPlaying && mounted) {
      _lastPlaying = playing;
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
      if (_controllerInitialized) {
        _pauseIfOffscreen();
      }
    });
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
    return visibleRect.height / videoRect.height >= 0.15;
  }

  void _pauseIfOffscreen() {
    if (_ready && _ctrl.value.isPlaying && !_isVisibleEnough()) {
      _ctrl.pause();
    }
  }

  Future<void> _togglePlayback() async {
    if (!_controllerInitialized) {
      await _initializeController();
      return;
    }
    if (!_ready) return;
    if (_ctrl.value.isPlaying) {
      await _ctrl.pause();
    } else if (_isVisibleEnough()) {
      await _ctrl.play();
    }
  }

  @override
  void dispose() {
    _scrollCheckTimer?.cancel();
    _controlsHideTimer?.cancel();
    if (_controllerInitialized) {
      widget.scrollController.removeListener(_handleScroll);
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

    final actualRatio = _ctrl.value.aspectRatio;
    final aspectRatio =
        actualRatio.isFinite && actualRatio > 0 ? actualRatio : 16 / 9;

    return AspectRatio(
      aspectRatio: aspectRatio,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Colors.black),
          FittedBox(
            fit: BoxFit.contain,
            child: SizedBox(
              width: _ctrl.value.size.width,
              height: _ctrl.value.size.height,
              child: VideoPlayer(_ctrl),
            ),
          ),
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _onVideoTap,
            ),
          ),
          if (_showControls)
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
