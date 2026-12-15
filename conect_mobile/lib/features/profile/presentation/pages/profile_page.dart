import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_saver/file_saver.dart';
import 'package:dio/dio.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

import '../../../../core/theme/theme_tokens.dart';
import '../../../../core/theme/super_admin_theme.dart';
import '../../../../shared/widgets/conect_card.dart';
import '../../../../shared/widgets/app_drawer.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/models/profile_model.dart';
import '../providers/profile_provider.dart';

/// Corporate brand colour used for the header and primary buttons.

/// Maximum width of the profile content on tablets / desktop.
const double _maxContentWidth = 900;

/// Maroon is hard to read on dark surfaces, so text / icons / indicators
/// that sit on a surface use a lighter tint of the same hue in dark themes.
/// Header and primary buttons always keep the exact brand maroon.
Color _accent(ThemeTokens theme) {
  return theme.primary;
}

ImageProvider<Object> _profilePostImageProvider(String url) {
  final normalized = url.trim();
  if (normalized.toLowerCase().startsWith('data:image/')) {
    final comma = normalized.indexOf(',');
    if (comma >= 0) {
      try {
        return MemoryImage(base64Decode(normalized.substring(comma + 1)));
      } on FormatException {
        // Let Image's errorBuilder show the existing unavailable-image state.
      }
    }
  }
  return NetworkImage(normalized);
}

class ProfilePage extends ConsumerStatefulWidget {
  final String? userId;

  const ProfilePage({
    super.key,
    this.userId,
  });

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  final ScrollController _scrollController = ScrollController();

  int _selectedTab = 0;
  bool _loadingMore = false;
  bool _followLoading = false;
  bool _bioExpanded = false;
  bool _showScrollTop = false;

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final GlobalKey _tabsKey = GlobalKey();

  bool get _isOwnProfile => widget.userId == null;

  String? _postsOwnerId() {
    final requestedId = widget.userId;
    if (requestedId != null && requestedId.isNotEmpty) return requestedId;

    final user = ref.read(authProvider).user;
    final id = user?.id;
    if (id == null || id.isEmpty) return null;
    if (id.startsWith('SCHOOL:') || id.startsWith('COLLEGE:')) return id;

    final isCollege = user!.institutionType.toUpperCase() == 'COLLEGE' ||
        user.role.toUpperCase().startsWith('COLLEGE_');
    return '${isCollege ? 'COLLEGE' : 'SCHOOL'}:$id';
  }

  /// Back arrow when this profile was opened on top of another screen,
  /// drawer menu when it is a root / drawer destination.
  bool _canGoBack(BuildContext context) {
    // The signed-in user's profile is a drawer destination even when the
    // nested router happens to have a previous route in its navigation stack.
    if (_isOwnProfile) return false;
    return widget.userId != null || Navigator.of(context).canPop();
  }

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  // --------------------------------------------------
  // SCROLLING AND REFRESH
  // --------------------------------------------------

  void _onScroll() {
    if (!_scrollController.hasClients) return;

    final shouldShowTop = _scrollController.position.pixels > 600;
    if (shouldShowTop != _showScrollTop && mounted) {
      setState(() => _showScrollTop = shouldShowTop);
    }

    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 400) {
      _loadMore();
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !mounted) return;

    final id = _postsOwnerId();

    if (id == null || id.isEmpty) return;

    _loadingMore = true;
    if (mounted) setState(() {});

    try {
      await ref.read(profilePostsNotifierProvider(id).notifier).loadMore();
    } catch (error) {
      debugPrint('Profile pagination error: $error');
    } finally {
      _loadingMore = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> _refresh() async {
    if (_isOwnProfile) {
      ref.invalidate(myProfileProvider);
    } else {
      ref.invalidate(userProfileProvider(widget.userId!));
    }

    final id = _postsOwnerId();
    final profileId = widget.userId ?? ref.read(authProvider).user?.id;

    if (id != null && id.isNotEmpty) {
      if (profileId != null && profileId.isNotEmpty) {
        ref.invalidate(profileFollowersProvider(profileId));
        ref.invalidate(profileFollowingProvider(profileId));
      }
      await ref.read(profilePostsNotifierProvider(id).notifier).loadInitial();
    }
  }

  // --------------------------------------------------
  // FOLLOW / UNFOLLOW
  // --------------------------------------------------

  Future<void> _toggleFollow(ProfileModel profile) async {
    if (_followLoading) return;

    setState(() => _followLoading = true);

    try {
      final repository = ref.read(profileRepositoryProvider);

      if (profile.isFollowing) {
        await repository.unfollowUser(profile.id);
      } else {
        await repository.followUser(profile.id);
      }

      if (!mounted) return;

      final currentUserId = ref.read(authProvider).user?.id;

      ref.invalidate(userProfileProvider(profile.id));
      ref.invalidate(myProfileProvider);

      ref.invalidate(profileFollowersProvider(profile.id));

      if (currentUserId != null && currentUserId.isNotEmpty) {
        ref.invalidate(profileFollowingProvider(currentUserId));
      }

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              profile.isFollowing
                  ? 'Unfollowed successfully'
                  : 'Following successfully',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not update follow status: $error'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _followLoading = false);
      }
    }
  }

  // --------------------------------------------------
  // FOLLOWERS / FOLLOWING BOTTOM SHEET
  // --------------------------------------------------

  void _showConnections(
    String userId, {
    required bool showFollowers,
  }) {
    final theme = ref.read(themeTokensProvider);
    final accent = _accent(theme);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Container(
          height: MediaQuery.of(sheetContext).size.height * 0.70,
          decoration: BoxDecoration(
            color: theme.surface,
            borderRadius: const BorderRadius.vertical(
              top: const Radius.circular(24),
            ),
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
              _sheetHandle(theme),
              Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        showFollowers ? 'Followers' : 'Following',
                        style: TextStyle(
                          color: theme.textPrimary,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(sheetContext),
                      icon: Icon(
                        Icons.close_rounded,
                        color: theme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Consumer(
                  builder: (context, ref, child) {
                    final asyncUsers = showFollowers
                        ? ref.watch(profileFollowersProvider(userId))
                        : ref.watch(profileFollowingProvider(userId));

                    return asyncUsers.when(
                      loading: () => Center(
                        child: CircularProgressIndicator(
                          color: accent,
                        ),
                      ),
                      error: (error, stack) => Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.error_outline,
                              size: 35,
                              color: theme.textMuted,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Unable to load users',
                              style: TextStyle(color: theme.textMuted),
                            ),
                            TextButton(
                              onPressed: () {
                                if (showFollowers) {
                                  ref.invalidate(
                                    profileFollowersProvider(userId),
                                  );
                                } else {
                                  ref.invalidate(
                                    profileFollowingProvider(userId),
                                  );
                                }
                              },
                              child: Text(
                                'Try again',
                                style: TextStyle(color: accent),
                              ),
                            ),
                          ],
                        ),
                      ),
                      data: (users) {
                        if (users.isEmpty) {
                          return Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.people_outline_rounded,
                                  size: 45,
                                  color: theme.textMuted,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  showFollowers
                                      ? 'No followers yet'
                                      : 'Not following anyone yet',
                                  style: TextStyle(
                                    color: theme.textMuted,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }

                        return ListView.separated(
                          itemCount: users.length,
                          separatorBuilder: (_, __) => Divider(
                            height: 1,
                            color: theme.border,
                          ),
                          itemBuilder: (context, index) {
                            final person = users[index];

                            return ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 5,
                              ),
                              leading: _connectionAvatar(
                                person.name,
                                person.avatarUrl,
                                theme,
                              ),
                              title: Text(
                                person.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: theme.textPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                person.username != null &&
                                        person.username!.isNotEmpty
                                    ? '@${person.username}'
                                    : _roleLabel(person.role),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: theme.textMuted),
                              ),
                              trailing: Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: 14,
                                color: theme.textMuted,
                              ),
                              onTap: () {
                                Navigator.pop(sheetContext);

                                Navigator.push(
                                  this.context,
                                  MaterialPageRoute(
                                    builder: (_) => ProfilePage(
                                      userId: person.id,
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _connectionAvatar(String name, String? url, ThemeTokens theme) {
    return CircleAvatar(
      radius: 23,
      backgroundColor: _accent(theme).withOpacity(0.12),
      child: ClipOval(
        child: url != null && url.isNotEmpty
            ? Image.network(
                url,
                width: 46,
                height: 46,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _initial(name, 18, theme),
              )
            : _initial(name, 18, theme),
      ),
    );
  }

  Widget _initial(String name, double size, ThemeTokens theme) {
    return Center(
      child: Text(
        name.isNotEmpty ? name[0].toUpperCase() : '?',
        style: TextStyle(
          color: _accent(theme),
          fontSize: size,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _sheetHandle(ThemeTokens theme) {
    return Container(
      height: 4,
      width: 42,
      decoration: BoxDecoration(
        color: theme.border,
        borderRadius: BorderRadius.circular(5),
      ),
    );
  }

  // --------------------------------------------------
  // MAIN BUILD
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeTokensProvider);
    final user = ref.watch(authProvider).user;

    final profileAsync = _isOwnProfile
        ? ref.watch(myProfileProvider)
        : ref.watch(userProfileProvider(widget.userId!));

    final isSuperAdmin =
        (_isOwnProfile ? user?.role : null)?.toUpperCase() == 'SUPER_ADMIN';

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor:
          isSuperAdmin ? SuperAdminTheme.background : theme.background,
      // Existing application drawer, attached to this page's Scaffold so the
      // menu icon always works (only when this page is a drawer destination).
      drawer: _canGoBack(context) ? null : const AppDrawer(),
      floatingActionButton: _showScrollTop
          ? FloatingActionButton.small(
              heroTag: 'profile_scroll_top',
              tooltip: 'Back to top',
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Colors.white,
              onPressed: () {
                HapticFeedback.selectionClick();
                _scrollController.animateTo(
                  0,
                  duration: const Duration(milliseconds: 450),
                  curve: Curves.easeOutCubic,
                );
              },
              child: const Icon(Icons.keyboard_arrow_up_rounded),
            )
          : null,
      // Exactly ONE header: this AppBar. The old in-body header is removed.
      appBar: _buildAppBar(context, profileAsync.valueOrNull),
      body: SafeArea(
        top: false,
        bottom: false,
        child: profileAsync.when(
          loading: () => _ProfileLoading(theme: theme),
          error: (error, stack) => _ProfileError(
            message: error.toString(),
            onRetry: _refresh,
            theme: theme,
          ),
          data: (profile) => _buildProfile(profile, theme),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // SINGLE CORPORATE MAROON HEADER
  // --------------------------------------------------

  PreferredSizeWidget _buildAppBar(
    BuildContext context,
    ProfileModel? profile,
  ) {
    // Back button when the profile was pushed on top of another screen
    // (e.g. from a followers list); drawer icon when this is the root
    // drawer destination. Never both.
    final canGoBack = _canGoBack(context);

    final title = profile == null
        ? 'Profile'
        : (profile.username != null && profile.username!.isNotEmpty
            ? '@${profile.username}'
            : profile.name);

    final isOwn = profile != null && (profile.isOwnProfile || _isOwnProfile);

    return AppBar(
      automaticallyImplyLeading: false,
      backgroundColor: Theme.of(context).colorScheme.primary,
      foregroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 4,
      scrolledUnderElevation: 4,
      shadowColor: const Color(0x33000000),
      toolbarHeight: 64,
      titleSpacing: 0,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      shape: const RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(
          bottom: const Radius.circular(18),
        ),
      ),
      leading: IconButton(
        tooltip: canGoBack ? 'Back' : 'Open navigation menu',
        icon: Icon(
          canGoBack ? Icons.arrow_back_rounded : Icons.menu_rounded,
          color: Colors.white,
          size: 24,
        ),
        onPressed: () {
          HapticFeedback.selectionClick();

          if (canGoBack) {
            Navigator.of(context).maybePop();
            return;
          }

          // Opens the existing AppDrawer attached to this Scaffold.
          _scaffoldKey.currentState?.openDrawer();
        },
      ),
      title: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
          if (profile != null) ...[
            const SizedBox(height: 2),
            Text(
              _roleLabel(profile.role),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withOpacity(0.78),
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
      actions: [
        if (profile != null)
          if (isOwn)
            IconButton(
              tooltip: 'Edit profile',
              onPressed: () {
                HapticFeedback.selectionClick();
                _editProfile(profile);
              },
              icon: const Icon(
                Icons.edit_outlined,
                color: Colors.white,
                size: 22,
              ),
            )
          else
            IconButton(
              tooltip: 'More options',
              onPressed: () {
                HapticFeedback.selectionClick();
                _showMoreOptions(profile);
              },
              icon: const Icon(
                Icons.more_horiz_rounded,
                color: Colors.white,
                size: 24,
              ),
            ),
        const SizedBox(width: 4),
      ],
    );
  }

  void _showMoreOptions(ProfileModel profile) {
    final theme = ref.read(themeTokensProvider);
    final accent = _accent(theme);

    showModalBottomSheet(
      context: context,
      backgroundColor: theme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(
          top: const Radius.circular(20),
        ),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              _sheetHandle(theme),
              const SizedBox(height: 6),
              ListTile(
                leading: Icon(Icons.share_outlined, color: accent),
                title: Text(
                  'Share profile',
                  style: TextStyle(color: theme.textPrimary),
                ),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _shareProfile(profile);
                },
              ),
              ListTile(
                leading: Icon(Icons.copy_outlined, color: accent),
                title: Text(
                  'Copy profile link',
                  style: TextStyle(color: theme.textPrimary),
                ),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _copyProfileLink(profile);
                },
              ),
              const SizedBox(height: 6),
            ],
          ),
        );
      },
    );
  }

  // --------------------------------------------------
  // PROFILE BODY
  // --------------------------------------------------

  Widget _buildProfile(
    ProfileModel profile,
    ThemeTokens theme,
  ) {
    final postsOwnerId =
        _isOwnProfile ? _postsOwnerId() ?? profile.id : profile.id;
    final postsAsync = ref.watch(
      profilePostsNotifierProvider(postsOwnerId),
    );

    return RefreshIndicator(
      color: _accent(theme),
      backgroundColor: theme.surface,
      onRefresh: _refresh,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final sidePad =
              width > _maxContentWidth ? (width - _maxContentWidth) / 2 : 0.0;
          final contentWidth =
              (width < _maxContentWidth ? width : _maxContentWidth);

          final columns = contentWidth < 600
              ? 3
              : contentWidth < 800
                  ? 4
                  : 5;

          return CustomScrollView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(
              parent: const BouncingScrollPhysics(),
            ),
            slivers: [
              SliverToBoxAdapter(
                child: Center(
                  child: ConstrainedBox(
                    constraints:
                        const BoxConstraints(maxWidth: _maxContentWidth),
                    child: Column(
                      children: [
                        _coverSection(profile, theme, contentWidth),
                        _profileInformation(profile, theme),
                        _statistics(profile, theme),
                        _profileActions(profile, theme),
                        _completenessCard(profile, theme),
                        KeyedSubtree(
                          key: _tabsKey,
                          child: _tabBar(theme),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              postsAsync.when(
                loading: () => SliverToBoxAdapter(
                  child: _ProfilePostLoading(theme: theme),
                ),
                error: (error, stack) => SliverToBoxAdapter(
                  child: _ProfilePostError(
                    theme: theme,
                    onRetry: () {
                      ref
                          .read(
                            profilePostsNotifierProvider(postsOwnerId).notifier,
                          )
                          .loadInitial();
                    },
                  ),
                ),
                data: (posts) {
                  final filteredPosts = posts.where((post) {
                    if (_selectedTab == 0) return true;

                    if (_selectedTab == 1) {
                      return post.mediaUrl != null && post.mediaUrl!.isNotEmpty;
                    }

                    // Tagged posts are currently not connected
                    // to a backend tagging relationship.
                    return false;
                  }).toList();

                  if (filteredPosts.isEmpty) {
                    return SliverToBoxAdapter(
                      child: _EmptyProfilePosts(
                        isOwnProfile: profile.isOwnProfile || _isOwnProfile,
                        theme: theme,
                        selectedTab: _selectedTab,
                      ),
                    );
                  }

                  return SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      sidePad + 8,
                      10,
                      sidePad + 8,
                      _loadingMore ? 10 : 110,
                    ),
                    sliver: SliverGrid(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final post = filteredPosts[index];
                          final hasMedia = post.mediaUrl != null &&
                              post.mediaUrl!.isNotEmpty;

                          return Material(
                            color: theme.surfaceAlt,
                            borderRadius: BorderRadius.circular(10),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                _showPostDetails(
                                  post.id,
                                  post.content,
                                  hasMedia ? post.mediaUrl : null,
                                  theme,
                                );
                              },
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  if (hasMedia)
                                    _postMedia(post.mediaUrl!, theme)
                                  else
                                    _textPost(post.content, theme),
                                  if (hasMedia)
                                    const Positioned(
                                      right: 7,
                                      top: 7,
                                      child: const Icon(
                                        Icons.layers_rounded,
                                        color: Colors.white,
                                        size: 16,
                                        shadows: [
                                          const Shadow(
                                            color: const Color(0x66000000),
                                            blurRadius: 4,
                                          ),
                                        ],
                                      ),
                                    ),
                                  if (hasMedia && _isVideoUrl(post.mediaUrl!))
                                    const Center(
                                      child: const Icon(
                                        Icons.play_circle_fill_rounded,
                                        color: Colors.white,
                                        size: 42,
                                        shadows: [
                                          const Shadow(
                                            color: const Color(0x99000000),
                                            blurRadius: 8,
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                        childCount: filteredPosts.length,
                      ),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        crossAxisSpacing: 6,
                        mainAxisSpacing: 6,
                        childAspectRatio: 1,
                      ),
                    ),
                  );
                },
              ),
              if (_loadingMore)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 110),
                    child: Center(
                      child: SizedBox(
                        height: 24,
                        width: 24,
                        child: CircularProgressIndicator(
                          color: _accent(theme),
                          strokeWidth: 2,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  // --------------------------------------------------
  // COVER AND AVATAR
  // --------------------------------------------------

  Widget _coverSection(
    ProfileModel profile,
    ThemeTokens theme,
    double contentWidth,
  ) {
    final hasCover =
        profile.coverImageUrl != null && profile.coverImageUrl!.isNotEmpty;

    final coverHeight = ((contentWidth - 32) * 0.34).clamp(120.0, 200.0);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            height: coverHeight,
            width: double.infinity,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                const BoxShadow(
                  color: const Color(0x14000000),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: hasCover
                  ? Image.network(
                      profile.coverImageUrl!,
                      fit: BoxFit.cover,
                      width: double.infinity,
                      height: coverHeight,
                      errorBuilder: (_, __, ___) => _coverFallback(),
                      loadingBuilder: (context, child, progress) {
                        if (progress == null) return child;

                        return Stack(
                          fit: StackFit.expand,
                          children: [
                            _coverFallback(),
                            const Center(
                              child: const SizedBox(
                                height: 22,
                                width: 22,
                                child: const CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    )
                  : _coverFallback(),
            ),
          ),

          // Tap the cover to view it full screen.
          Positioned.fill(
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  HapticFeedback.selectionClick();
                  _openPhotoViewer(
                    url: profile.coverImageUrl,
                    title: 'Cover photo',
                    emptyMessage: 'No cover photo added yet',
                  );
                },
              ),
            ),
          ),

          // Tap the avatar to view the profile photo full screen.
          Positioned(
            left: 16,
            bottom: -48,
            child: GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                _openPhotoViewer(
                  url: profile.avatarUrl,
                  title: profile.name,
                  heroTag: 'avatar_${profile.id}_$hashCode',
                  emptyMessage: 'No profile photo added yet',
                );
              },
              child: Hero(
                tag: 'avatar_${profile.id}_$hashCode',
                child: _avatar(profile, 43, theme),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _coverFallback() {
    return Container(
      color: Theme.of(context).colorScheme.primary,
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 30),
      child: Icon(
        Icons.account_circle_outlined,
        size: 75,
        color: Colors.white.withOpacity(0.12),
      ),
    );
  }

  Widget _avatar(ProfileModel profile, double radius, ThemeTokens theme) {
    final hasAvatar =
        profile.avatarUrl != null && profile.avatarUrl!.isNotEmpty;

    final verified = _roleLabel(profile.role) != 'Public User';

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // Professional gradient ring around the photo.
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Theme.of(context).colorScheme.primary,
                Color.lerp(Theme.of(context).colorScheme.primary, Colors.white, 0.28)!
              ],
            ),
            boxShadow: [
              const BoxShadow(
                color: const Color(0x33000000),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: theme.surface,
              shape: BoxShape.circle,
            ),
            child: ClipOval(
              child: SizedBox(
                width: radius * 2,
                height: radius * 2,
                child: hasAvatar
                    ? Image.network(
                        profile.avatarUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) =>
                            _initialsAvatar(profile.name, radius),
                        loadingBuilder: (context, child, progress) {
                          if (progress == null) return child;

                          return Container(
                            color: theme.surfaceAlt,
                            alignment: Alignment.center,
                            child: SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: _accent(theme),
                              ),
                            ),
                          );
                        },
                      )
                    : _initialsAvatar(profile.name, radius),
              ),
            ),
          ),
        ),
        if (verified)
          Positioned(
            right: 2,
            bottom: 4,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary,
                shape: BoxShape.circle,
                border: Border.all(color: theme.surface, width: 2),
              ),
              child: const Icon(
                Icons.verified_rounded,
                color: Colors.white,
                size: 14,
              ),
            ),
          ),
      ],
    );
  }

  /// Polished initials avatar used when there is no photo.
  Widget _initialsAvatar(String name, double radius) {
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Theme.of(context).colorScheme.primary,
            Color.lerp(Theme.of(context).colorScheme.primary, Colors.black, 0.18)!
          ],
        ),
      ),
      child: Text(
        name.isNotEmpty ? name[0].toUpperCase() : '?',
        style: TextStyle(
          color: Colors.white,
          fontSize: radius * 0.9,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  // --------------------------------------------------
  // PROFILE INFORMATION
  // --------------------------------------------------

  Widget _profileInformation(
    ProfileModel profile,
    ThemeTokens theme,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 60, 22, 12),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    profile.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: theme.textPrimary,
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _roleBadge(profile.role, theme),
              ],
            ),
            if (profile.username != null && profile.username!.isNotEmpty) ...[
              const SizedBox(height: 4),
              // Tap the username to copy it.
              InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: () {
                  HapticFeedback.selectionClick();
                  _copyText('@${profile.username}', 'Username copied');
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          '@${profile.username}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: theme.textMuted,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        Icons.copy_rounded,
                        size: 12,
                        color: theme.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (profile.bio != null && profile.bio!.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              _bioSection(profile.bio!.trim(), theme),
            ],
          ],
        ),
      ),
    );
  }

  Widget _roleBadge(String role, ThemeTokens theme) {
    final accent = _accent(theme);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: accent.withOpacity(0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: accent.withOpacity(0.22),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.verified_rounded,
            color: accent,
            size: 13,
          ),
          const SizedBox(width: 5),
          Text(
            _roleLabel(role),
            style: TextStyle(
              color: accent,
              fontWeight: FontWeight.w800,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // PROFILE STATISTICS
  // --------------------------------------------------

  Widget _statistics(
    ProfileModel profile,
    ThemeTokens theme,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 12,
      ),
      child: ConectCard(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
        child: Row(
          children: [
            _statItem(
              'Posts',
              profile.postsCount,
              theme,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _selectedTab = 0);
                _scrollToTabs();
              },
            ),
            _statDivider(theme),
            _statItem(
              'Followers',
              profile.followersCount,
              theme,
              onTap: () {
                HapticFeedback.selectionClick();
                _showConnections(
                  profile.id,
                  showFollowers: true,
                );
              },
            ),
            _statDivider(theme),
            _statItem(
              'Following',
              profile.followingCount,
              theme,
              onTap: () {
                HapticFeedback.selectionClick();
                _showConnections(
                  profile.id,
                  showFollowers: false,
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _statItem(
    String label,
    int value,
    ThemeTokens theme, {
    VoidCallback? onTap,
  }) {
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: 6,
              horizontal: 2,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  // Count-up animation when the number appears or changes.
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: value.toDouble()),
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.easeOutCubic,
                    builder: (context, animated, _) => Text(
                      animated.round().toString(),
                      style: TextStyle(
                        color: theme.textPrimary,
                        fontSize: 21,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: theme.textMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _statDivider(ThemeTokens theme) {
    return Container(
      width: 1,
      height: 38,
      color: theme.border,
    );
  }

  // --------------------------------------------------
  // PROFILE ACTIONS
  // --------------------------------------------------

  Widget _profileActions(
    ProfileModel profile,
    ThemeTokens theme,
  ) {
    final isOwn = profile.isOwnProfile || _isOwnProfile;
    final accent = _accent(theme);

    final shapeStyle = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(11),
    );

    // Primary action: Edit Profile (own) or Follow (other user).
    final Widget primary;

    if (isOwn) {
      primary = ElevatedButton.icon(
        onPressed: () {
          HapticFeedback.selectionClick();
          _editProfile(profile);
        },
        icon: const Icon(Icons.edit_outlined, size: 17),
        label: const Text(
          'Edit Profile',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: Theme.of(context).colorScheme.primary,
          foregroundColor: Colors.white,
          elevation: 1,
          shape: shapeStyle,
          textStyle: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 12.5,
          ),
        ),
      );
    } else if (profile.isFollowing) {
      primary = OutlinedButton.icon(
        onPressed: _followLoading ? null : () => _toggleFollow(profile),
        icon: _followLoading
            ? SizedBox(
                height: 16,
                width: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: accent,
                ),
              )
            : const Icon(Icons.person_remove_alt_1_outlined, size: 17),
        label: const Text(
          'Unfollow',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: accent,
          side: BorderSide(color: accent, width: 1.2),
          shape: shapeStyle,
          textStyle: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 12.5,
          ),
        ),
      );
    } else {
      primary = ElevatedButton.icon(
        onPressed: _followLoading ? null : () => _toggleFollow(profile),
        icon: _followLoading
            ? const SizedBox(
                height: 16,
                width: 16,
                child: const CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.person_add_alt_1_rounded, size: 17),
        label: const Text(
          'Follow',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: Theme.of(context).colorScheme.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor:
              Theme.of(context).colorScheme.primary.withOpacity(0.75),
          disabledForegroundColor: Colors.white,
          elevation: 1,
          shape: shapeStyle,
          textStyle: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 12.5,
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(height: 46, child: primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: SizedBox(
              height: 46,
              child: OutlinedButton.icon(
                onPressed: () {
                  HapticFeedback.selectionClick();
                  _shareProfile(profile);
                },
                icon: const Icon(Icons.share_outlined, size: 17),
                label: const Text(
                  'Share Profile',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: accent,
                  side: BorderSide(color: accent, width: 1.2),
                  shape: shapeStyle,
                  textStyle: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // SHARE PROFILE
  // --------------------------------------------------

  void _shareProfile(ProfileModel profile) {
    _showShareSheet(profile);
  }

  Future<void> _copyProfileLink(ProfileModel profile) async {
    final link = _profileLink(profile.id);

    await Clipboard.setData(
      ClipboardData(text: link),
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: const Text('Profile link copied'),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  // --------------------------------------------------
  // PROFILE TABS
  // --------------------------------------------------

  Widget _tabBar(ThemeTokens theme) {
    final accent = _accent(theme);

    final tabs = [
      (Icons.grid_on_rounded, 'Posts'),
      (Icons.photo_library_outlined, 'Media'),
      (Icons.person_pin_outlined, 'Tagged'),
    ];

    return Container(
      decoration: BoxDecoration(
        color: theme.surface,
        border: Border(
          top: BorderSide(color: theme.border),
          bottom: BorderSide(color: theme.border),
        ),
      ),
      child: Row(
        children: List.generate(tabs.length, (index) {
          final selected = _selectedTab == index;

          return Expanded(
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();

                setState(() {
                  _selectedTab = index;
                });
              },
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  AnimatedScale(
                    scale: selected ? 1.08 : 1,
                    duration: const Duration(milliseconds: 180),
                    child: Icon(
                      tabs[index].$1,
                      color: selected ? accent : theme.textMuted,
                      size: 21,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    tabs[index].$2,
                    style: TextStyle(
                      color: selected ? accent : theme.textMuted,
                      fontSize: 11,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 9),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeInOut,
                    height: 3,
                    margin: const EdgeInsets.symmetric(horizontal: 18),
                    decoration: BoxDecoration(
                      color: selected ? accent : Colors.transparent,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

  // --------------------------------------------------
  // POST DISPLAY
  // --------------------------------------------------

  Widget _postMedia(String url, ThemeTokens theme) {
    if (_isVideoUrl(url)) {
      return _ProfileVideoThumbnail(url: url, theme: theme);
    }

    return Image(
      image: _profilePostImageProvider(url),
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (_, __, ___) {
        return Container(
          color: theme.surfaceAlt,
          alignment: Alignment.center,
          child: Icon(
            Icons.broken_image_outlined,
            color: theme.textMuted,
            size: 27,
          ),
        );
      },
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;

        return Container(
          color: theme.surfaceAlt,
          alignment: Alignment.center,
          child: SizedBox(
            height: 22,
            width: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: _accent(theme),
            ),
          ),
        );
      },
    );
  }

  bool _isVideoUrl(String url) {
    final normalized = url.trim().toLowerCase();
    final path = Uri.tryParse(normalized)?.path.toLowerCase() ?? normalized;
    return normalized.startsWith('data:video/') ||
        path.endsWith('.mp4') ||
        path.endsWith('.mov') ||
        path.endsWith('.webm') ||
        path.endsWith('.avi') ||
        path.endsWith('.m4v');
  }

  Widget _textPost(
    String content,
    ThemeTokens theme,
  ) {
    return Container(
      color: theme.surfaceAlt,
      padding: const EdgeInsets.all(10),
      alignment: Alignment.center,
      child: Text(
        content,
        maxLines: 7,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: theme.textPrimary,
          fontSize: 10.5,
          height: 1.5,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  // --------------------------------------------------
  // POST DETAILS BOTTOM SHEET
  // --------------------------------------------------

  void _showPostDetails(
    String postId,
    String content,
    String? mediaUrl,
    ThemeTokens theme,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetContext).size.height * 0.85,
          ),
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 35),
          decoration: BoxDecoration(
            color: theme.surface,
            borderRadius: const BorderRadius.vertical(
              top: const Radius.circular(24),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: _sheetHandle(theme),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Post',
                        style: TextStyle(
                          color: theme.textPrimary,
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(sheetContext),
                      icon: Icon(
                        Icons.close_rounded,
                        color: theme.textMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ActionChip(
                      avatar: const Icon(Icons.share_outlined, size: 17),
                      label: const Text('Share'),
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        _sharePost(postId, content);
                      },
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.link_rounded, size: 17),
                      label: const Text('Copy link'),
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        _copyPostLink(postId);
                      },
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.download_outlined, size: 17),
                      label: const Text('Download post'),
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        _downloadPost(postId, content, mediaUrl);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (mediaUrl != null && mediaUrl.isNotEmpty) ...[
                          if (_isVideoUrl(mediaUrl))
                            _ProfileVideoViewer(url: mediaUrl, theme: theme)
                          else
                            GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                _openPhotoViewer(
                                  url: mediaUrl,
                                  title: 'Post',
                                  emptyMessage: 'Image unavailable',
                                );
                              },
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxHeight: 280),
                                  child: Image(
                                    image: _profilePostImageProvider(mediaUrl),
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Container(
                                      height: 120,
                                      color: theme.surfaceAlt,
                                      alignment: Alignment.center,
                                      child: Icon(
                                        Icons.broken_image_outlined,
                                        color: theme.textMuted,
                                      ),
                                    ),
                                    loadingBuilder: (context, child, progress) {
                                      if (progress == null) return child;

                                      return Container(
                                        height: 120,
                                        color: theme.surfaceAlt,
                                        alignment: Alignment.center,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: _accent(theme),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ),
                          const SizedBox(height: 14),
                        ],
                        SelectableText(
                          content,
                          style: TextStyle(
                            color: theme.textPrimary,
                            fontSize: 14,
                            height: 1.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (content.trim().isNotEmpty) ...[
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        _copyText(content, 'Post text copied');
                      },
                      icon: const Icon(Icons.copy_rounded, size: 17),
                      label: const Text('Copy text'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _accent(theme),
                        side: BorderSide(color: _accent(theme), width: 1.2),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                        ),
                        textStyle: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  String _postLink(String postId) => kIsWeb
      ? Uri.base.replace(fragment: '/posts/$postId').toString()
      : 'https://conect.app/#/posts/$postId';

  Future<void> _sharePost(String postId, String content) async {
    final link = _postLink(postId);
    await Share.share(
      [if (content.trim().isNotEmpty) content.trim(), link].join('\n\n'),
      subject: 'Shared from Conect',
    );
  }

  Future<void> _copyPostLink(String postId) async {
    await Clipboard.setData(ClipboardData(text: _postLink(postId)));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: const Text('Post link copied')),
    );
  }

  Future<void> _downloadPost(
    String postId,
    String content,
    String? mediaUrl,
  ) async {
    try {
      final hasMedia = mediaUrl != null && mediaUrl.trim().isNotEmpty;
      final mediaPath = hasMedia ? Uri.tryParse(mediaUrl)?.path ?? '' : '';
      final extension = hasMedia
          ? RegExp(r'\.([A-Za-z0-9]{2,5})$').firstMatch(mediaPath)?.group(1) ??
              (_isVideoUrl(mediaUrl) ? 'mp4' : 'jpg')
          : 'txt';
      final bytes = hasMedia
          ? (await Dio().get<List<int>>(
              mediaUrl,
              options: Options(responseType: ResponseType.bytes),
            ))
              .data
          : Uint8List.fromList(utf8.encode(
              '$content\n\n${_postLink(postId)}',
            ));
      if (bytes == null || bytes.isEmpty) {
        throw StateError('The post file is empty');
      }
      await FileSaver.instance.saveFile(
        name: 'conect_post_$postId',
        bytes: Uint8List.fromList(bytes),
        fileExtension: extension,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: const Text('Post downloaded')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not download post: $error')),
      );
    }
  }

  // --------------------------------------------------
  // EDIT PROFILE
  // --------------------------------------------------

  Future<void> _editProfile(ProfileModel profile) async {
    final nameController = TextEditingController(
      text: profile.name,
    );

    final usernameController = TextEditingController(
      text: profile.username ?? '',
    );

    final bioController = TextEditingController(
      text: profile.bio ?? '',
    );

    final formKey = GlobalKey<FormState>();

    bool saving = false;
    XFile? selectedAvatar;
    XFile? selectedCover;
    Uint8List? avatarPreview;
    Uint8List? coverPreview;

    Future<void> pickPhoto({
      required bool isCover,
      required StateSetter setDialogState,
      required BuildContext dialogContext,
    }) async {
      try {
        final file = await ImagePicker().pickImage(
          source: ImageSource.gallery,
          maxWidth: isCover ? 1800 : 1000,
          imageQuality: 86,
        );
        if (file == null) return;
        final bytes = await file.readAsBytes();
        if (!dialogContext.mounted) return;
        setDialogState(() {
          if (isCover) {
            selectedCover = file;
            coverPreview = bytes;
          } else {
            selectedAvatar = file;
            avatarPreview = bytes;
          }
        });
      } catch (error) {
        if (!dialogContext.mounted) return;
        ScaffoldMessenger.of(dialogContext).showSnackBar(
          SnackBar(content: Text('Could not open photo picker: $error')),
        );
      }
    }

    try {
      await showDialog(
        context: context,
        builder: (dialogContext) {
          final theme = ref.read(themeTokensProvider);

          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                backgroundColor: theme.surface,
                insetPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 24,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                title: Text(
                  'Edit Profile',
                  style: TextStyle(
                    color: theme.textPrimary,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                content: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Form(
                    key: formKey,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _editPhotoSection(
                            profile: profile,
                            theme: theme,
                            avatarPreview: avatarPreview,
                            coverPreview: coverPreview,
                            enabled: !saving,
                            onPickAvatar: () => pickPhoto(
                              isCover: false,
                              setDialogState: setDialogState,
                              dialogContext: dialogContext,
                            ),
                            onPickCover: () => pickPhoto(
                              isCover: true,
                              setDialogState: setDialogState,
                              dialogContext: dialogContext,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _editField(
                            nameController,
                            'Full name',
                            theme,
                            required: true,
                          ),
                          const SizedBox(height: 14),
                          _editField(
                            usernameController,
                            'Username',
                            theme,
                            username: true,
                          ),
                          const SizedBox(height: 14),
                          _editField(
                            bioController,
                            'Bio',
                            theme,
                            maxLines: 4,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed:
                        saving ? null : () => Navigator.pop(dialogContext),
                    child: Text(
                      'Cancel',
                      style: TextStyle(color: theme.textMuted),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: saving
                        ? null
                        : () async {
                            final pageMessenger =
                                ScaffoldMessenger.of(this.context);
                            usernameController.text = _normalizeUsername(
                              usernameController.text,
                            );
                            if (!formKey.currentState!.validate()) {
                              return;
                            }

                            setDialogState(() => saving = true);

                            try {
                              final repository =
                                  ref.read(profileRepositoryProvider);
                              final avatarUrl = selectedAvatar == null
                                  ? null
                                  : await repository.uploadProfileImage(
                                      selectedAvatar!,
                                    );
                              final coverImageUrl = selectedCover == null
                                  ? null
                                  : await repository.uploadProfileImage(
                                      selectedCover!,
                                    );
                              await repository.updateMyProfile(
                                name: nameController.text.trim(),
                                username: usernameController.text.trim().isEmpty
                                    ? null
                                    : usernameController.text.trim(),
                                bio: bioController.text.trim(),
                                avatarUrl: avatarUrl,
                                coverImageUrl: coverImageUrl,
                              );
                            } catch (error) {
                              if (!dialogContext.mounted) return;
                              setDialogState(() => saving = false);
                              ScaffoldMessenger.of(dialogContext).showSnackBar(
                                SnackBar(
                                  content: Text('Update failed: $error'),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                              return;
                            }

                            if (!mounted || !dialogContext.mounted) return;
                            Navigator.pop(dialogContext);

                            ref.invalidate(myProfileProvider);
                            ref.invalidate(userProfileProvider(profile.id));
                            await ref.read(authProvider.notifier).refreshUser();

                            if (!mounted || !pageMessenger.mounted) return;
                            pageMessenger.showSnackBar(
                              const SnackBar(
                                content:
                                    const Text('Profile updated successfully'),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: saving
                        ? const SizedBox(
                            height: 17,
                            width: 17,
                            child: const CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Save changes',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                ],
              );
            },
          );
        },
      );
    } finally {
      nameController.dispose();
      usernameController.dispose();
      bioController.dispose();
    }
  }

  Widget _editPhotoSection({
    required ProfileModel profile,
    required ThemeTokens theme,
    required Uint8List? avatarPreview,
    required Uint8List? coverPreview,
    required bool enabled,
    required VoidCallback onPickAvatar,
    required VoidCallback onPickCover,
  }) {
    final initial =
        profile.name.isNotEmpty ? profile.name[0].toUpperCase() : '?';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Profile photos',
          style: TextStyle(
            color: theme.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Add a profile photo and a cover image.',
          style: TextStyle(color: theme.textMuted, fontSize: 12),
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            height: 118,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(
                  color: theme.surfaceAlt,
                  child: coverPreview != null
                      ? Image.memory(coverPreview, fit: BoxFit.cover)
                      : (profile.coverImageUrl?.isNotEmpty == true
                          ? Image.network(
                              profile.coverImageUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const Center(
                                child: const Icon(Icons.landscape_outlined,
                                    size: 34),
                              ),
                            )
                          : const Center(
                              child: const Icon(Icons.landscape_outlined,
                                  size: 34),
                            )),
                ),
                Positioned(
                  right: 8,
                  bottom: 8,
                  child: ElevatedButton.icon(
                    onPressed: enabled ? onPickCover : null,
                    icon: const Icon(Icons.photo_camera_outlined, size: 16),
                    label: const Text('Change cover'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.surface,
                      foregroundColor: Theme.of(context).colorScheme.primary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      textStyle: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ClipOval(
              child: SizedBox(
                width: 58,
                height: 58,
                child: avatarPreview != null
                    ? Image.memory(avatarPreview, fit: BoxFit.cover)
                    : (profile.avatarUrl?.isNotEmpty == true
                        ? Image.network(
                            profile.avatarUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Center(
                              child: Text(
                                initial,
                                style: const TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          )
                        : Center(
                            child: Text(
                              initial,
                              style: const TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          )),
              ),
            ),
            SizedBox(
              width: 112,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Profile photo',
                    style: TextStyle(
                      color: theme.textPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Shown beside your posts',
                    style: TextStyle(color: theme.textMuted, fontSize: 10.5),
                  ),
                ],
              ),
            ),
            OutlinedButton.icon(
              onPressed: enabled ? onPickAvatar : null,
              icon: const Icon(Icons.add_a_photo_outlined, size: 16),
              label: const Text('Change photo'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.primary,
                side: BorderSide(color: theme.border),
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 9,
                ),
                textStyle: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Divider(color: theme.border, height: 1),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _editField(
    TextEditingController controller,
    String label,
    ThemeTokens theme, {
    bool required = false,
    bool username = false,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      style: TextStyle(color: theme.textPrimary),
      validator: (value) {
        final text = value?.trim() ?? '';
        if (required && text.isEmpty) return '$label is required';
        if (username &&
            text.isNotEmpty &&
            !RegExp(r'^[a-z0-9_]{3,30}$').hasMatch(text)) {
          return 'Use 3–30 lowercase letters, numbers, or underscores';
        }
        return null;
      },
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: theme.textMuted),
        filled: true,
        fillColor: theme.surfaceAlt,
        contentPadding: const EdgeInsets.all(14),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide(color: theme.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide(
            color: _accent(theme),
            width: 1.5,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide(color: theme.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide(color: theme.danger),
        ),
      ),
    );
  }

  String _normalizeUsername(String value) =>
      value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '_');

  // --------------------------------------------------
  // INTERACTIVE EXTRAS
  // --------------------------------------------------

  Future<void> _copyText(String text, String message) async {
    await Clipboard.setData(ClipboardData(text: text));

    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  void _scrollToTabs() {
    final tabsContext = _tabsKey.currentContext;
    if (tabsContext == null) return;

    Scrollable.ensureVisible(
      tabsContext,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
      alignment: 0.02,
    );
  }

  /// Bio with a Read more / Show less toggle for long text.
  Widget _bioSection(String bio, ThemeTokens theme) {
    final isLong = bio.length > 130 || '\n'.allMatches(bio).length >= 3;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          alignment: Alignment.topLeft,
          curve: Curves.easeInOut,
          child: Text(
            bio,
            maxLines: (_bioExpanded || !isLong) ? null : 3,
            overflow: (_bioExpanded || !isLong)
                ? TextOverflow.visible
                : TextOverflow.ellipsis,
            style: TextStyle(
              color: theme.textPrimary,
              fontSize: 13,
              height: 1.55,
            ),
          ),
        ),
        if (isLong)
          InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _bioExpanded = !_bioExpanded);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                _bioExpanded ? 'Show less' : 'Read more',
                style: TextStyle(
                  color: _accent(theme),
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// Own profile only: nudges the user to fill in editable fields.
  /// Tapping opens the existing Edit Profile dialog.
  Widget _completenessCard(ProfileModel profile, ThemeTokens theme) {
    final isOwn = profile.isOwnProfile || _isOwnProfile;
    if (!isOwn) return const SizedBox.shrink();

    final hasUsername =
        profile.username != null && profile.username!.trim().isNotEmpty;
    final hasBio = profile.bio != null && profile.bio!.trim().isNotEmpty;

    const total = 3;
    final done = 1 + (hasUsername ? 1 : 0) + (hasBio ? 1 : 0);

    if (done == total) return const SizedBox.shrink();

    final missing = !hasUsername && !hasBio
        ? 'Add a username and a short bio'
        : !hasUsername
            ? 'Add a username'
            : 'Add a short bio';

    final accent = _accent(theme);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Material(
        color: theme.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            HapticFeedback.selectionClick();
            _editProfile(profile);
          },
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: theme.border),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: accent.withOpacity(0.10),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    color: accent,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Profile ${(done / total * 100).round()}% complete',
                        style: TextStyle(
                          color: theme.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        missing,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: theme.textMuted,
                          fontSize: 11.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: done / total,
                          minHeight: 6,
                          backgroundColor: theme.surfaceAlt,
                          valueColor: AlwaysStoppedAnimation<Color>(accent),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.chevron_right_rounded,
                  color: theme.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showShareSheet(ProfileModel profile) {
    final theme = ref.read(themeTokensProvider);
    final accent = _accent(theme);
    final link = _profileLink(profile.id);
    final hasUsername =
        profile.username != null && profile.username!.isNotEmpty;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: theme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius:
            const BorderRadius.vertical(top: const Radius.circular(22)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(child: _sheetHandle(theme)),
                const SizedBox(height: 18),
                Text(
                  'Share profile',
                  style: TextStyle(
                    color: theme.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  profile.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: theme.textMuted, fontSize: 12.5),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: theme.surfaceAlt,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: theme.border),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.link_rounded, color: accent, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          link,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: theme.textPrimary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.pop(sheetContext);
                            _copyProfileLink(profile);
                          },
                          icon: const Icon(Icons.copy_rounded, size: 17),
                          label: const Text('Copy link'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                                Theme.of(context).colorScheme.primary,
                            foregroundColor: Colors.white,
                            elevation: 1,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(11),
                            ),
                            textStyle: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(sheetContext);
                            Share.share(
                              'View ${profile.name} on Conect:\n$link',
                              subject: 'Shared from Conect',
                            );
                          },
                          icon: const Icon(Icons.share_outlined, size: 17),
                          label: const Text('Share'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: accent,
                            side: BorderSide(color: accent, width: 1.2),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(11),
                            ),
                            textStyle: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (hasUsername) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: SizedBox(
                          height: 46,
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Navigator.pop(sheetContext);
                              _copyText(
                                '@${profile.username}',
                                'Username copied',
                              );
                            },
                            icon: const Icon(
                              Icons.alternate_email_rounded,
                              size: 17,
                            ),
                            label: const Text('Copy username'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: accent,
                              side: BorderSide(color: accent, width: 1.2),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(11),
                              ),
                              textStyle: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _profileLink(String profileId) => kIsWeb
      ? Uri.base.replace(fragment: '/profile/$profileId').toString()
      : 'https://conect.app/#/profile/$profileId';

  void _openPhotoViewer({
    required String? url,
    required String title,
    required String emptyMessage,
    String? heroTag,
  }) {
    if (url == null || url.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(emptyMessage),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _PhotoViewerPage(
          url: url,
          title: title,
          heroTag: heroTag,
        ),
      ),
    );
  }

  // --------------------------------------------------
  // ROLE LABELS
  // --------------------------------------------------

  String _roleLabel(String role) {
    return switch (role.toUpperCase()) {
      'SUPER_ADMIN' => 'Super Admin',
      'ADMIN' || 'COLLEGE_ADMIN' => 'Admin',
      'TEACHER' || 'COLLEGE_FACULTY' => 'Teacher',
      'PARENT' => 'Parent',
      'STUDENT' || 'COLLEGE_STUDENT' => 'Student',
      'STAFF' => 'Staff',
      _ => 'Public User',
    };
  }
}

// --------------------------------------------------
// FULL-SCREEN PHOTO VIEWER (pinch to zoom, drag to pan)
// --------------------------------------------------

class _PhotoViewerPage extends StatelessWidget {
  final String url;
  final String title;
  final String? heroTag;

  const _PhotoViewerPage({
    required this.url,
    required this.title,
    this.heroTag,
  });

  @override
  Widget build(BuildContext context) {
    Widget image = InteractiveViewer(
      minScale: 1,
      maxScale: 5,
      child: Center(
        child: Image(
          image: _profilePostImageProvider(url),
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.broken_image_outlined,
                color: Colors.white70,
                size: 48,
              ),
              const SizedBox(height: 10),
              const Text(
                'Unable to load photo',
                style: const TextStyle(color: Colors.white70),
              ),
            ],
          ),
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;

            return const SizedBox(
              height: 28,
              width: 28,
              child: const CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            );
          },
        ),
      ),
    );

    if (heroTag != null) {
      image = Hero(tag: heroTag!, child: image);
    }

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        title: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        leading: IconButton(
          tooltip: 'Close',
          icon: const Icon(Icons.close_rounded, color: Colors.white),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: SafeArea(child: image),
    );
  }
}

// --------------------------------------------------
// PROFILE LOADING
// --------------------------------------------------

class _ProfileLoading extends StatelessWidget {
  final ThemeTokens theme;

  const _ProfileLoading({required this.theme});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: CircularProgressIndicator(
        color: _accent(theme),
      ),
    );
  }
}

class _ProfilePostLoading extends StatelessWidget {
  final ThemeTokens theme;

  const _ProfilePostLoading({required this.theme});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(35),
      child: Center(
        child: CircularProgressIndicator(
          color: _accent(theme),
        ),
      ),
    );
  }
}

// --------------------------------------------------
// PROFILE ERROR
// --------------------------------------------------

class _ProfileError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  final ThemeTokens theme;

  const _ProfileError({
    required this.message,
    required this.onRetry,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.person_off_outlined,
              size: 50,
              color: _accent(theme),
            ),
            const SizedBox(height: 14),
            Text(
              'Could not load profile',
              style: TextStyle(
                color: theme.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: theme.textMuted),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --------------------------------------------------
// POST ERROR
// --------------------------------------------------

class _ProfilePostError extends StatelessWidget {
  final VoidCallback onRetry;
  final ThemeTokens theme;

  const _ProfilePostError({
    required this.onRetry,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(30),
      child: Center(
        child: Column(
          children: [
            Icon(
              Icons.cloud_off_outlined,
              size: 35,
              color: _accent(theme),
            ),
            const SizedBox(height: 10),
            Text(
              'Unable to load posts',
              style: TextStyle(color: theme.textMuted),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: onRetry,
              child: Text(
                'Try again',
                style: TextStyle(color: _accent(theme)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --------------------------------------------------
// EMPTY POSTS STATE
// --------------------------------------------------

class _EmptyProfilePosts extends StatelessWidget {
  final bool isOwnProfile;
  final ThemeTokens theme;
  final int selectedTab;

  const _EmptyProfilePosts({
    required this.isOwnProfile,
    required this.theme,
    this.selectedTab = 0,
  });

  @override
  Widget build(BuildContext context) {
    final title = selectedTab == 1
        ? 'No media posts yet'
        : selectedTab == 2
            ? 'No tagged posts yet'
            : isOwnProfile
                ? 'Share your first post'
                : 'No posts yet';

    final description = selectedTab == 1
        ? 'Photos and videos will appear here.'
        : selectedTab == 2
            ? 'Posts you are tagged in will appear here.'
            : isOwnProfile
                ? 'Your campus moments will appear here.'
                : 'This user has not shared any posts.';

    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 55,
        horizontal: 25,
      ),
      child: Column(
        children: [
          Icon(
            selectedTab == 1
                ? Icons.photo_library_outlined
                : selectedTab == 2
                    ? Icons.person_pin_outlined
                    : Icons.grid_on_outlined,
            size: 45,
            color: theme.textMuted,
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: theme.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            description,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: theme.textMuted,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileVideoThumbnail extends StatefulWidget {
  final String url;
  final ThemeTokens theme;

  const _ProfileVideoThumbnail({required this.url, required this.theme});

  @override
  State<_ProfileVideoThumbnail> createState() => _ProfileVideoThumbnailState();
}

class _ProfileVideoThumbnailState extends State<_ProfileVideoThumbnail> {
  VideoPlayerController? _controller;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _initializePreview();
  }

  Future<void> _initializePreview() async {
    try {
      final controller =
          VideoPlayerController.networkUrl(Uri.parse(widget.url));
      _controller = controller;
      await controller.initialize();
      await controller.setLooping(true);
      await controller.setVolume(0);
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
    final controller = _controller;
    final initialized = controller?.value.isInitialized == true;
    if (_failed) {
      return Container(
        color: widget.theme.surfaceAlt,
        alignment: Alignment.center,
        child: Icon(
          Icons.video_file_outlined,
          color: widget.theme.textMuted,
          size: 28,
        ),
      );
    }
    if (!initialized) {
      return Container(
        color: widget.theme.surfaceAlt,
        alignment: Alignment.center,
        child: SizedBox(
          height: 22,
          width: 22,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: _accent(widget.theme),
          ),
        ),
      );
    }

    final size = controller!.value.size;
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: size.width,
          height: size.height,
          child: VideoPlayer(controller),
        ),
      ),
    );
  }
}

class _ProfileVideoViewer extends StatefulWidget {
  final String url;
  final ThemeTokens theme;

  const _ProfileVideoViewer({required this.url, required this.theme});

  @override
  State<_ProfileVideoViewer> createState() => _ProfileVideoViewerState();
}

class _ProfileVideoViewerState extends State<_ProfileVideoViewer> {
  VideoPlayerController? _controller;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _initializePlayer();
  }

  Future<void> _initializePlayer() async {
    try {
      final controller =
          VideoPlayerController.networkUrl(Uri.parse(widget.url));
      _controller = controller;
      await controller.initialize();
      await controller.setLooping(true);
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
    final controller = _controller;
    final initialized = controller?.value.isInitialized == true;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        height: 230,
        width: double.infinity,
        color: Colors.black,
        child: _failed
            ? Center(
                child: Text(
                  'This video could not be played.',
                  style: TextStyle(color: widget.theme.textOnPrimary),
                ),
              )
            : !initialized
                ? Center(
                    child: CircularProgressIndicator(
                      color: widget.theme.textOnPrimary,
                      strokeWidth: 2,
                    ),
                  )
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      VideoPlayer(controller!),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (controller.value.isPlaying) {
                            controller.pause();
                          } else {
                            controller.play();
                          }
                          setState(() {});
                        },
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black.withValues(alpha: .12),
                                Colors.transparent,
                                Colors.black.withValues(alpha: .46),
                              ],
                            ),
                          ),
                          child: Stack(
                            children: [
                              if (!controller.value.isPlaying)
                                const Center(
                                  child: const Icon(
                                    Icons.play_circle_fill_rounded,
                                    size: 58,
                                    color: Colors.white,
                                  ),
                                ),
                              Positioned(
                                left: 10,
                                right: 10,
                                bottom: 8,
                                child: VideoProgressIndicator(
                                  controller,
                                  allowScrubbing: true,
                                  colors: VideoProgressColors(
                                    playedColor: _accent(widget.theme),
                                    bufferedColor: Colors.white54,
                                    backgroundColor: Colors.white30,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }
}
