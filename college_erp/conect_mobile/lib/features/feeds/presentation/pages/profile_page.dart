import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shimmer/shimmer.dart';

import '../../../../core/network/community_client.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/cached_image.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/feed_api.dart';
import '../../data/feed_models.dart';
import 'edit_profile_page.dart';
import 'follow_list_page.dart';
import 'post_detail_page.dart';

// Palette shared with the Feeds page.
const Color _bg = Color(0xFFF5F6FA);
const Color _ink = Color(0xFF0F172A);
const Color _muted = Color(0xFF64748B);
const Color _line = Color(0xFFE8EAF2);
const Color _gold = Color(0xFFFFC53D);
const Color _goldDeep = Color(0xFFF0931E);
const Color _danger = Color(0xFFE5383B);

/// Keeps the layout phone-shaped on tablets and web.
const double _maxWidth = 600;

BoxDecoration _cardBox([double radius = 20]) => BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(radius),
      boxShadow: [
        BoxShadow(
            color: AppColors.primary.withOpacity(.08),
            blurRadius: 18,
            offset: const Offset(0, 6)),
      ],
    );

class ProfilePage extends ConsumerStatefulWidget {
  final String userId;
  const ProfilePage({super.key, required this.userId});

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  FeedProfile? _profile;
  bool _profileLoading = true;
  bool _postsLoading = false;
  bool _uploading = false;
  bool _followBusy = false;
  int _tab = 0;
  final List<FeedPost> _posts = [];
  int _page = 1;
  bool _hasMore = true;
  String? _postsError;
  int _request = 0; // ignores late responses from a previous tab
  final _scroll = ScrollController();

  static const _perPage = 20;

  bool get _isMe {
    final userId = ref.read(authProvider).user?.id;
    return userId != null &&
        (userId == widget.userId || widget.userId == 'COLLEGE:$userId');
  }

  /// Every other profile (user, college admin, or college) can be followed.
  bool _canFollow(FeedProfile p) => !_isMe;

  String _full(String path) =>
      path.startsWith('http') ? path : '${DioClient.origin}$path';

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _loadProfile();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final pos = _scroll.position;
    if (pos.pixels >= pos.maxScrollExtent - 300) _loadMore();
  }

  Future<void> _loadProfile() async {
    setState(() => _profileLoading = true);
    try {
      final p = await FeedApi.instance.getProfile(widget.userId);
      if (!mounted) return;
      setState(() {
        _profile = p;
        _profileLoading = false;
      });
      await _loadPosts(reset: true);
    } catch (e) {
      if (mounted) {
        setState(() => _profileLoading = false);
        _snack('Error: $e');
      }
    }
  }

  Future<void> _loadPosts({bool reset = false}) async {
    if (!reset && _postsLoading) return;
    if (reset) {
      _page = 1;
      _posts.clear();
      _hasMore = true;
      _postsError = null;
    }
    final request = ++_request;
    setState(() => _postsLoading = true);
    try {
      final res = await FeedApi.instance
          .profilePosts(widget.userId, tab: _tabKey(), page: _page);
      if (!mounted || request != _request) return;
      setState(() {
        _posts.addAll(res);
        _hasMore = res.length >= _perPage;
        _postsLoading = false;
      });
    } catch (e) {
      if (!mounted || request != _request) return;
      setState(() {
        _postsLoading = false;
        _postsError = e.toString();
      });
    }
  }

  Future<void> _loadMore() async {
    if (_postsLoading || !_hasMore) return;
    _page += 1;
    await _loadPosts();
  }

  /// Re-reads one post's page so counts are right after leaving its detail view.
  Future<void> _syncPost(int index) async {
    final request = _request;
    try {
      final res = await FeedApi.instance.profilePosts(widget.userId,
          tab: _tabKey(), page: index ~/ _perPage + 1);
      if (!mounted || request != _request || index >= _posts.length) return;
      final fresh = res.where((e) => e.id == _posts[index].id);
      if (fresh.isNotEmpty) setState(() => _posts[index] = fresh.first);
    } catch (_) {}
  }

  Future<void> _refresh() async => _loadProfile();

  String _tabKey() => switch (_tab) {
        1 => 'replies',
        2 => 'media',
        3 => 'reposts',
        _ => 'posts',
      };

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _toggleFollow(FeedProfile p) async {
    if (_followBusy) return;
    setState(() => _followBusy = true);
    final next = !p.isFollowing;
    try {
      final res = await FeedApi.instance.follow(p.id, next);
      if (!mounted) return;
      setState(() {
        _profile = p.copyWith(
          isFollowing: next,
          followers: (res['followersCount'] as num?)?.toInt() ??
              (res['followers'] as num?)?.toInt() ??
              p.followers,
        );
      });
      _snack(next ? 'Following' : 'Unfollowed');
    } catch (e) {
      if (mounted) _snack('Failed: $e');
    } finally {
      if (mounted) setState(() => _followBusy = false);
    }
  }

  Future<void> _pickAndUpload({required bool cover}) async {
    final picked = ImagePicker();
    final img = await picked.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: cover ? 1400 : 800,
    );
    if (img == null) return;
    setState(() => _uploading = true);
    try {
      final bytes = await img.readAsBytes();
      if (cover) {
        await FeedApi.instance.uploadCover(bytes, img.name);
      } else {
        await FeedApi.instance.uploadAvatar(bytes, img.name);
      }
      await _loadProfile();
      if (mounted) _snack(cover ? 'Banner updated' : 'Photo updated');
    } catch (e) {
      if (mounted) _snack('Upload failed: ${_uploadError(e)}');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  String _uploadError(Object e) {
    if (e is DioException) {
      final data = e.response?.data;
      if (data is Map && data['message'] != null) {
        return data['message'].toString();
      }
      if (e.type == DioExceptionType.badResponse) {
        return 'Server rejected the image (${e.response?.statusCode})';
      }
      return e.message ?? 'network error';
    }
    return e.toString();
  }

  void _zoom(String url) {
    final full = _full(url);
    Navigator.push(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.textOnPrimary,
          ),
          body: Center(
            child: InteractiveViewer(
              minScale: 1,
              maxScale: 5,
              child: CachedImage(full, fit: BoxFit.contain),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.of(context).padding.top + kToolbarHeight;
    return Scaffold(
      backgroundColor: _bg,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: Colors.transparent,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        centerTitle: true,
        automaticallyImplyLeading: false,
        leading: Navigator.of(context).canPop()
            ? Center(
                child: IconButton.filled(
                  tooltip: 'Back',
                  style: IconButton.styleFrom(backgroundColor: Colors.white),
                  icon: const Icon(Icons.arrow_back_rounded,
                      color: AppColors.primary),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              )
            : null,
        title: Text(
          _isMe ? 'My Profile' : 'Profile',
          style: const TextStyle(
              fontWeight: FontWeight.w800, fontSize: 19, color: Colors.white),
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
            onSelected: (v) {
              if (v == 'share') {
                Share.share(
                    '${_profile?.name ?? 'Profile'}\n${DioClient.origin}/feed/profile/${widget.userId}');
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'share', child: Text('Share profile')),
            ],
          ),
        ],
      ),
      body: Stack(
        children: [
          // Purple header wash behind the app bar and banner.
          Container(
            height: topInset + 110,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0, .55, 1],
                colors: [
                  Color.lerp(AppColors.primary, Colors.black, .15)!,
                  AppColors.primary,
                  AppColors.primary.withOpacity(0),
                ],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(top: topInset),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _maxWidth),
                child: _profileLoading
                    ? _skeleton()
                    : _profile == null
                        ? _notFound()
                        : RefreshIndicator(
                            color: AppColors.primary,
                            onRefresh: _refresh,
                            child: _content(),
                          ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _notFound() => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.person_off_rounded,
                size: 40, color: AppColors.primary),
            const SizedBox(height: 14),
            const Text('Profile not found', style: TextStyle(color: _muted)),
            const SizedBox(height: 12),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              onPressed: _loadProfile,
              child: const Text('Retry'),
            ),
          ],
        ),
      );

  Widget _content() {
    final p = _profile!;
    final media = MediaQuery.of(context);
    final width =
        media.size.width > _maxWidth ? _maxWidth : media.size.width;

    return ListView(
      controller: _scroll,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.only(bottom: 24 + media.padding.bottom),
      children: [
        _header(p, width),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(p.name,
                        style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            color: _ink)),
                  ),
                  if (_verified(p)) ...[
                    const SizedBox(width: 6),
                    const Icon(Icons.verified_rounded,
                        size: 21, color: AppColors.primary),
                  ],
                ],
              ),
              if ((p.role ?? '').isNotEmpty) ...[
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.school_rounded,
                        size: 19, color: AppColors.primary),
                    const SizedBox(width: 6),
                    Text(_roleLabel(p.role!),
                        style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700)),
                  ],
                ),
              ],
              if ((p.bio ?? '').isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(p.bio!,
                    style: const TextStyle(
                        fontSize: 13.5, height: 1.45, color: _muted)),
              ],
              if (p.academic != null) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if ((p.academic!['course']?.toString() ?? '').isNotEmpty)
                      _chip(Icons.laptop_mac_rounded,
                          p.academic!['course'].toString()),
                    if (p.academic!['semester'] != null)
                      _chip(Icons.school_rounded,
                          'Sem ${p.academic!['semester']}'),
                    if ((p.academic!['department']?.toString() ?? '')
                        .isNotEmpty)
                      _chip(Icons.code_rounded,
                          p.academic!['department'].toString()),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              _statsCard(p),
              const SizedBox(height: 14),
              _tabs(),
              const SizedBox(height: 14),
            ],
          ),
        ),
        _postsBody(p),
      ],
    );
  }

  // ───────────────────── BANNER + AVATAR ─────────────────────
  Widget _header(FeedProfile p, double width) {
    final cover = p.coverUrl;
    final hasCover = cover != null && cover.isNotEmpty;
    final hasAvatar = p.avatarUrl != null && p.avatarUrl!.isNotEmpty;
    final coverH = (width * .34).clamp(130.0, 210.0);
    final size = (width * .26).clamp(88.0, 128.0);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: SizedBox(
        height: coverH + size * .32,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: coverH,
              child: GestureDetector(
                onTap: hasCover ? () => _zoom(cover) : null,
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.primary, AppColors.primaryLight],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: hasCover
                      ? CachedImage(_full(cover),
                          fit: BoxFit.cover,
                          width: width,
                          height: coverH,
                          errorBuilder: (_, __, ___) => const SizedBox.shrink())
                      : const Align(
                          alignment: Alignment(.85, -.6),
                          child: Text('Dream • Learn • Achieve',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontStyle: FontStyle.italic,
                                  fontWeight: FontWeight.w600)),
                        ),
                ),
              ),
            ),
            if (_isMe)
              Positioned(left: 10, top: 10, child: _coverEditButton()),
            Positioned(
              left: 12,
              bottom: 0,
              child: Stack(
                children: [
                  GestureDetector(
                    onTap: hasAvatar ? () => _zoom(p.avatarUrl!) : null,
                    child: Container(
                      width: size,
                      height: size,
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient:
                            LinearGradient(colors: [_gold, _goldDeep]),
                      ),
                      child: Container(
                        clipBehavior: Clip.antiAlias,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                            shape: BoxShape.circle, color: _bg),
                        child: hasAvatar
                            ? CachedImage(_full(p.avatarUrl!),
                                width: size, height: size, fit: BoxFit.cover)
                            : Text(
                                p.name.isNotEmpty
                                    ? p.name[0].toUpperCase()
                                    : '?',
                                style: TextStyle(
                                    fontSize: size * .38,
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ),
                  if (_isMe)
                    Positioned(
                        right: 0, bottom: 2, child: _avatarEditButton()),
                ],
              ),
            ),
            Positioned(
              right: 4,
              bottom: 0,
              child: _isMe
                  ? _editButton()
                  : _canFollow(p)
                      ? _followButton(p)
                      : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }

  bool _verified(FeedProfile p) =>
      p.role == 'COLLEGE_ADMIN' || p.role == 'SUPER_ADMIN';

  Widget _editButton() => OutlinedButton.icon(
        onPressed: () async {
          await Navigator.push(context,
              MaterialPageRoute(builder: (_) => const EditProfilePage()));
          _loadProfile();
        },
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: AppColors.primary,
          side: const BorderSide(color: AppColors.primary),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        ),
        icon: const Icon(Icons.edit_rounded, size: 18),
        label: const Text('Edit Profile',
            style: TextStyle(fontWeight: FontWeight.w800)),
      );

  Widget _followButton(FeedProfile p) {
    final following = p.isFollowing;
    return ElevatedButton.icon(
      onPressed: _followBusy ? null : () => _toggleFollow(p),
      style: ElevatedButton.styleFrom(
        backgroundColor: following ? Colors.white : AppColors.primary,
        foregroundColor: following ? AppColors.primary : Colors.white,
        side: const BorderSide(color: AppColors.primary),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
      ),
      icon: Icon(following ? Icons.check_rounded : Icons.person_add_rounded,
          size: 18),
      label: Text(following ? 'Following' : 'Follow',
          style: const TextStyle(fontWeight: FontWeight.w800)),
    );
  }

  Widget _coverEditButton() => Tooltip(
        message: 'Change banner',
        child: Material(
          color: Colors.black.withOpacity(0.35),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: _uploading ? null : () => _pickAndUpload(cover: true),
            child: const Padding(
              padding: EdgeInsets.all(8),
              child: Icon(Icons.camera_alt_rounded,
                  color: Colors.white, size: 17),
            ),
          ),
        ),
      );

  Widget _avatarEditButton() => Tooltip(
        message: 'Change photo',
        child: Material(
          color: AppColors.primary,
          shape: const CircleBorder(
              side: BorderSide(color: Colors.white, width: 2)),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: _uploading ? null : () => _pickAndUpload(cover: false),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: _uploading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.photo_camera_rounded,
                      color: Colors.white, size: 16),
            ),
          ),
        ),
      );

  // ───────────────────────── STATS ─────────────────────────
  Widget _statsCard(FeedProfile p) => Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: _cardBox(),
        child: Row(
          children: [
            _stat(Icons.article_rounded, 'Posts', p.posts),
            _statDivider(),
            _stat(Icons.group_rounded, 'Followers', p.followers,
                onTap: () => _openFollow(following: false)),
            _statDivider(),
            _stat(Icons.how_to_reg_rounded, 'Following', p.following,
                onTap: () => _openFollow(following: true)),
            _statDivider(),
            _stat(Icons.repeat_rounded, 'Reposts', p.reposts),
          ],
        ),
      );

  Widget _stat(IconData icon, String label, int v, {VoidCallback? onTap}) =>
      Expanded(
        child: InkWell(
          onTap: onTap,
          child: Column(
            children: [
              Icon(icon, size: 24, color: AppColors.primary),
              const SizedBox(height: 4),
              Text(NumberFormat.compact().format(v),
                  style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: _ink)),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label,
                    style: const TextStyle(fontSize: 12, color: _muted)),
              ),
            ],
          ),
        ),
      );

  Widget _statDivider() => Container(width: 1, height: 52, color: _line);

  void _openFollow({required bool following}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FollowListPage(
          userId: widget.userId,
          following: following,
          title: following ? 'Following' : 'Followers',
        ),
      ),
    );
  }

  // ───────────────────────── TABS ─────────────────────────
  Widget _tabs() {
    const labels = ['Posts', 'Replies', 'Media', 'Reposts'];
    const icons = [
      Icons.grid_view_rounded,
      Icons.chat_bubble_outline_rounded,
      Icons.play_circle_outline_rounded,
      Icons.repeat_rounded,
    ];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: _cardBox(30),
      child: Row(
        children: List.generate(4, (i) {
          final active = _tab == i;
          final color = active ? Colors.white : _muted;
          return Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (_tab == i) return;
                setState(() => _tab = i);
                _loadPosts(reset: true);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: active ? AppColors.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icons[i], size: 17, color: color),
                      const SizedBox(width: 5),
                      Text(labels[i],
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: color)),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  // ───────────────────────── POSTS ─────────────────────────
  Widget _postsBody(FeedProfile profile) {
    if (_postsLoading && _posts.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(40),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    if (_postsError != null && _posts.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          children: [
            const Icon(Icons.error_outline_rounded,
                color: AppColors.danger, size: 32),
            const SizedBox(height: 8),
            const Text('Could not load posts', style: TextStyle(color: _ink)),
            const SizedBox(height: 8),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              onPressed: () => _loadPosts(reset: true),
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }
    if (_posts.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(40),
        child: Center(
            child: Text('Nothing here yet', style: TextStyle(color: _muted))),
      );
    }
    return Column(
      children: [
        for (var i = 0; i < _posts.length; i++)
          _ProfilePostCard(
            key: ValueKey('$_tab-${_posts[i].id}-$i'),
            post: _posts[i],
            profile: profile,
            onReturn: () => _syncPost(i),
          ),
        if (_postsLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
      ],
    );
  }

  Widget _chip(IconData icon, String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: AppColors.primary.withOpacity(0.08),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: _ink),
            const SizedBox(width: 6),
            Flexible(
              child: Text(t,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 12,
                      color: _ink,
                      fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      );

  Widget _skeleton() => Shimmer.fromColors(
        baseColor: const Color(0xFFEDEFF6),
        highlightColor: const Color(0xFFF7F8FC),
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          children: [
            _box(double.infinity, 150, 24),
            const SizedBox(height: 14),
            Align(alignment: Alignment.centerLeft, child: _box(96, 96, 48)),
            const SizedBox(height: 14),
            _box(double.infinity, 22, 6),
            const SizedBox(height: 14),
            _box(double.infinity, 90, 20),
            const SizedBox(height: 14),
            _box(double.infinity, 180, 20),
          ],
        ),
      );

  Widget _box(double w, double h, double r) => Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(r),
        ),
      );

  String _roleLabel(String r) => switch (r) {
        'COLLEGE_STUDENT' || 'STUDENT' => 'Student',
        'COLLEGE_FACULTY' || 'TEACHER' => 'Teacher',
        'PARENT' => 'Parent',
        'COLLEGE_ADMIN' => 'College Admin',
        _ => r,
      };
}

// ═════════════════════════ POST CARD ═════════════════════════
class _ProfilePostCard extends StatefulWidget {
  final FeedPost post;
  final FeedProfile profile;
  final Future<void> Function() onReturn;
  const _ProfilePostCard({
    super.key,
    required this.post,
    required this.profile,
    required this.onReturn,
  });

  @override
  State<_ProfilePostCard> createState() => _ProfilePostCardState();
}

class _ProfilePostCardState extends State<_ProfilePostCard> {
  late bool _clapped = widget.post.clapped;
  late bool _reposted = widget.post.reposted;
  late int _claps = widget.post.clapCount;
  late int _reposts = widget.post.repostCount;

  @override
  void didUpdateWidget(covariant _ProfilePostCard old) {
    super.didUpdateWidget(old);
    if (old.post != widget.post) {
      _clapped = widget.post.clapped;
      _reposted = widget.post.reposted;
      _claps = widget.post.clapCount;
      _reposts = widget.post.repostCount;
    }
  }

  String _url(String path) {
    if (path.startsWith('http') || path.startsWith('data:')) return path;
    final origin = widget.post.source == 'SCHOOL'
        ? CommunityClient.origin
        : DioClient.origin;
    return '$origin$path';
  }

  String _timeAgo(DateTime d) {
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} mins ago';
    if (diff.inHours < 24) return '${diff.inHours} hrs ago';
    if (diff.inDays < 7) return '${diff.inDays} days ago';
    return DateFormat('MMM d, yyyy').format(d);
  }

  Future<void> _open() async {
    await Navigator.push(context,
        MaterialPageRoute(builder: (_) => PostDetailPage(post: widget.post)));
    if (mounted) await widget.onReturn();
  }

  Future<void> _clap() async {
    final on = !_clapped;
    setState(() {
      _clapped = on;
      _claps += on ? 1 : -1;
    });
    try {
      final r = await FeedApi.instance
          .clap(widget.post.id, on, source: widget.post.source);
      if (mounted) {
        setState(
            () => _claps = (r['clapCount'] as num?)?.toInt() ?? _claps);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _clapped = !on;
          _claps += on ? -1 : 1;
        });
      }
    }
  }

  Future<void> _repost() async {
    final on = !_reposted;
    setState(() {
      _reposted = on;
      _reposts += on ? 1 : -1;
    });
    try {
      final r = await FeedApi.instance
          .repost(widget.post.id, on, source: widget.post.source);
      if (mounted) {
        setState(() =>
            _reposts = (r['repostCount'] as num?)?.toInt() ?? _reposts);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _reposted = !on;
          _reposts += on ? -1 : 1;
        });
      }
    }
  }

  Widget _image(String path, double width, double height) {
    final url = _url(path);
    const broken = Center(child: Icon(Icons.broken_image_rounded));
    if (url.startsWith('data:image/')) {
      try {
        return Image.memory(base64Decode(url.split(',').last),
            width: width,
            height: height,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => broken);
      } catch (_) {
        return broken;
      }
    }
    return CachedImage(url, width: width, height: height, fit: BoxFit.cover);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.post;
    final authorName = p.author?.name ?? '';
    final name = authorName.isNotEmpty ? authorName : widget.profile.name;
    final avatar =
        p.author != null ? p.author!.avatarUrl : widget.profile.avatarUrl;
    final hasImage = (p.imageUrl ?? '').isNotEmpty;
    final hasVideo = (p.videoUrl ?? '').isNotEmpty;

    final initial = Center(
      child: Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
          style: const TextStyle(
              color: AppColors.primary, fontWeight: FontWeight.w900)),
    );

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: const EdgeInsets.all(12),
      decoration: _cardBox(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(
                    shape: BoxShape.circle, color: _gold),
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: const BoxDecoration(
                      shape: BoxShape.circle, color: _bg),
                  child: (avatar ?? '').isNotEmpty
                      ? CachedImage(_url(avatar!),
                          width: 40,
                          height: 40,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => initial)
                      : initial,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: _ink)),
                    Text(_timeAgo(p.publishedAt),
                        style:
                            const TextStyle(fontSize: 11.5, color: _muted)),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Post options',
                icon: const Icon(Icons.more_vert_rounded, color: _ink),
                onSelected: (v) {
                  if (v == 'open') {
                    _open();
                  } else {
                    Share.share(
                        '${p.title}\n\n${DioClient.origin}/feed/${p.id}',
                        subject: p.title);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'open', child: Text('View post')),
                  PopupMenuItem(value: 'share', child: Text('Share post')),
                ],
              ),
            ],
          ),
          InkWell(
            onTap: _open,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 8),
                if ((p.replyContent ?? '').isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(.06),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text('Replied: ${p.replyContent!}',
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5, color: _ink)),
                  ),
                Text(p.title,
                    style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: _ink)),
                if ((p.content ?? '').isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(p.content!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 13, height: 1.4, color: _muted)),
                ],
                if (hasImage || hasVideo) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: LayoutBuilder(
                      builder: (_, c) {
                        final h = c.maxWidth * 7 / 16;
                        return SizedBox(
                          height: h,
                          width: c.maxWidth,
                          child: hasImage
                              ? _image(p.imageUrl!, c.maxWidth, h)
                              : const ColoredBox(
                                  color: Colors.black,
                                  child: Icon(Icons.play_circle_fill_rounded,
                                      color: Colors.white, size: 54),
                                ),
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _action(
                const Text('👏', style: TextStyle(fontSize: 16)),
                _claps > 0 ? '$_claps Clap' : 'Clap',
                _clapped ? _danger : _ink,
                _clap,
              ),
              const SizedBox(width: 8),
              _action(
                const Icon(Icons.repeat_rounded,
                    size: 18, color: AppColors.success),
                _reposts > 0 ? '$_reposts Circulate' : 'Circulate',
                _reposted ? AppColors.success : _ink,
                _repost,
              ),
              const SizedBox(width: 8),
              _action(
                const Icon(Icons.chat_bubble_outline_rounded,
                    size: 17, color: AppColors.primary),
                p.commentCount > 0 ? '${p.commentCount} Comment' : 'Comment',
                _ink,
                _open,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _action(
          Widget icon, String label, Color color, VoidCallback onTap) =>
      Expanded(
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Container(
            height: 38,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _line),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  icon,
                  const SizedBox(width: 6),
                  Text(label,
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: color)),
                ],
              ),
            ),
          ),
        ),
      );
}