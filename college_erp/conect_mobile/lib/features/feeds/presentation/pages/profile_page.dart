import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shimmer/shimmer.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/cached_image.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/feed_api.dart';
import '../../data/feed_models.dart';
import 'edit_profile_page.dart';
import 'follow_list_page.dart';
import 'post_detail_page.dart';

// Premium palette — shared with the Feeds page for visual consistency.
const Color _bg = Color(0xFFF5F6FA);
const Color _ink = Color(0xFF0F172A);
const Color _muted = Color(0xFF64748B);
const Color _line = Color(0xFFE8EAF2);
const Color _gold = Color(0xFFFFC53D);
const Color _goldDeep = Color(0xFFF0931E);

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
    if (reset) {
      _page = 1;
      _posts.clear();
      _hasMore = true;
      _postsError = null;
    }
    if (_postsLoading) return;
    setState(() => _postsLoading = true);
    try {
      final res = await FeedApi.instance
          .profilePosts(widget.userId, tab: _tabKey(), page: _page);
      if (!mounted) return;
      setState(() {
        _posts.addAll(res);
        _hasMore = res.length >= _perPage;
        _postsLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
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
              backgroundColor: AppColors.primary, foregroundColor: AppColors.textOnPrimary,),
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

  LinearGradient _heroGradient() => const LinearGradient(
        colors: [AppColors.primary, AppColors.primaryLight],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  /// Same soft gradient the Feeds page uses, for a consistent premium canvas.
  BoxDecoration _canvas() => BoxDecoration(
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
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: Text(
          _isMe ? 'My Profile' : 'Profile',
          style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 18,
              color: Colors.white),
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
      body: Container(
        decoration: _canvas(),
        child: SafeArea(
          bottom: false,
          child: _profileLoading
              ? _skeleton()
              : _profile == null
                  ? _notFound()
                  : RefreshIndicator(
                      color: AppColors.primary,
                      onRefresh: _refresh,
                      child: _build(),
                    ),
        ),
      ),
    );
  }

  Widget _notFound() => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.person_off_rounded,
                  size: 40, color: AppColors.primary),
            ),
            const SizedBox(height: 14),
            const Text('Profile not found',
                style: TextStyle(color: _muted)),
            const SizedBox(height: 12),
            FilledButton(
              style:
                  FilledButton.styleFrom(backgroundColor: AppColors.primary),
              onPressed: _loadProfile,
              child: const Text('Retry'),
            ),
          ],
        ),
      );

  Widget _build() {
    final p = _profile!;
    final cover = p.coverUrl;
    return ListView(
      controller: _scroll,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        // ── Cover / banner (rounded, premium) ──
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: GestureDetector(
            onTap:
                (cover != null && cover.isNotEmpty) ? () => _zoom(cover) : null,
            child: Container(
              height: 168,
              decoration: BoxDecoration(
                gradient: _heroGradient(),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                      color: AppColors.primary.withOpacity(0.25),
                      blurRadius: 22,
                      offset: const Offset(0, 10)),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  (cover != null && cover.isNotEmpty)
                      ? CachedImage(_full(cover),
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const SizedBox.shrink())
                      : const SizedBox.shrink(),
                  if (_isMe)
                    Positioned(
                      right: 12,
                      bottom: 12,
                      child: _coverEditButton(),
                    ),
                ],
              ),
            ),
          ),
        ),
        // ── Body ──
        Container(
          transform: Matrix4.translationValues(0, -46, 0),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Stack(
                    children: [
                      GestureDetector(
                        onTap: (p.avatarUrl != null && p.avatarUrl!.isNotEmpty)
                            ? () => _zoom(p.avatarUrl!)
                            : null,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [_gold, _goldDeep],
                            ),
                          ),
                          child: Container(
                            padding: const EdgeInsets.all(3),
                            decoration: const BoxDecoration(
                                shape: BoxShape.circle, color: Colors.white),
                            child: CircleAvatar(
                              radius: 38,
                              backgroundColor: _bg,
                              child: (p.avatarUrl != null &&
                                      p.avatarUrl!.isNotEmpty)
                                  ? ClipOval(
                                      child: CachedImage(_full(p.avatarUrl!),
                                          width: 76,
                                          height: 76,
                                          fit: BoxFit.cover),
                                    )
                                  : Text(
                                      p.name.isNotEmpty
                                          ? p.name[0].toUpperCase()
                                          : '?',
                                      style: const TextStyle(
                                          fontSize: 30,
                                          color: AppColors.primary,
                                          fontWeight: FontWeight.w800)),
                            ),
                          ),
                        ),
                      ),
                      if (_isMe)
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: _avatarEditButton(),
                        ),
                    ],
                  ),
                  const Spacer(),
                  if (_isMe)
                    _editButton()
                  else if (_canFollow(p))
                    _followButton(p),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Flexible(
                    child: Text(p.name,
                        style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -.3,
                            color: _ink)),
                  ),
                  if (_verified(p)) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                          color: _gold, shape: BoxShape.circle),
                      child: const Icon(Icons.verified_rounded,
                          size: 15, color: Colors.white),
                    ),
                  ],
                ],
              ),
              if ((p.role ?? '').isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(_roleLabel(p.role!),
                      style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.accent,
                          fontWeight: FontWeight.w700)),
                ),
              if ((p.bio ?? '').isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(p.bio!,
                    style: const TextStyle(
                        fontSize: 13.5, height: 1.5, color: _ink)),
              ],
              if (p.academic != null) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if ((p.academic!['course']?.toString() ?? '').isNotEmpty)
                      _chip(p.academic!['course'].toString()),
                    if (p.academic!['semester'] != null)
                      _chip('Sem ${p.academic!['semester']}'),
                    if ((p.academic!['department']?.toString() ?? '')
                        .isNotEmpty)
                      _chip(p.academic!['department'].toString()),
                  ],
                ),
              ],
              const SizedBox(height: 18),
              _statsCard(p),
            ],
          ),
        ),
        // ── Tabs ──
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _line),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withOpacity(0.03),
                    blurRadius: 12,
                    offset: const Offset(0, 4)),
              ],
            ),
            child: Row(
              children: [
                for (var i = 0; i < 4; i++)
                  Expanded(child: _tabButton(i)),
              ],
            ),
          ),
        ),
        _postsBody(),
      ],
    );
  }

  bool _verified(FeedProfile p) =>
      p.role == 'COLLEGE_ADMIN' || p.role == 'SUPER_ADMIN';

  Widget _tabButton(int i) {
    final active = _tab == i;
    return InkWell(
      onTap: () {
        if (_tab == i) return;
        setState(() => _tab = i);
        _loadPosts(reset: true);
      },
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: BoxDecoration(
          color: active ? AppColors.primary.withOpacity(0.08) : null,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Center(
          child: Text(['Posts', 'Replies', 'Media', 'Reposts'][i],
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                color: active ? AppColors.primary : _muted,
              )),
        ),
      ),
    );
  }

  Widget _postsBody() {
    if (_postsLoading && _posts.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(40),
        child: Center(
            child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2))),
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
              style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary),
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
        ..._posts.map(_postTile),
        if (_postsLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2)),
          ),
      ],
    );
  }

  Widget _editButton() => OutlinedButton.icon(
        onPressed: () async {
          await Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const EditProfilePage()));
          _loadProfile();
        },
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: AppColors.primary,
          side: BorderSide(color: AppColors.primary.withOpacity(0.4)),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        ),
        icon: const Icon(Icons.edit_rounded, size: 18),
        label: const Text('Edit',
            style: TextStyle(fontWeight: FontWeight.w800)),
      );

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
                  color: Colors.white, size: 18),
            ),
          ),
        ),
      );

  Widget _avatarEditButton() => Tooltip(
        message: 'Change photo',
        child: Material(
          color: AppColors.primary,
          shape: const CircleBorder(),
          elevation: 2,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: _uploading ? null : () => _pickAndUpload(cover: false),
            child: _uploading
                ? const Padding(
                    padding: EdgeInsets.all(6),
                    child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white)),
                  )
                : const Padding(
                    padding: EdgeInsets.all(6),
                    child: Icon(Icons.photo_camera_rounded,
                        color: Colors.white, size: 16),
                  ),
          ),
        ),
      );

  Widget _followButton(FeedProfile p) {
    final following = p.isFollowing;
    return ElevatedButton.icon(
      onPressed: _followBusy ? null : () => _toggleFollow(p),
      style: ElevatedButton.styleFrom(
        backgroundColor: following ? Colors.white : AppColors.primary,
        foregroundColor: following ? AppColors.primary : Colors.white,
        elevation: following ? 0 : 6,
        shadowColor: AppColors.primary.withOpacity(0.4),
        side: BorderSide(
            color: following
                ? AppColors.primary.withOpacity(0.4)
                : AppColors.primary),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
      ),
      icon: Icon(
        following ? Icons.check_rounded : Icons.person_add_rounded,
        size: 18,
      ),
      label: Text(
        following ? 'Following' : 'Follow',
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
      ),
    );
  }

  Widget _statsCard(FeedProfile p) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _line),
          boxShadow: [
            BoxShadow(
                color: AppColors.primary.withOpacity(0.06),
                blurRadius: 18,
                offset: const Offset(0, 8)),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _stat('Posts', p.posts),
            _statDivider(),
            _stat('Followers', p.followers,
                onTap: () => _openFollow(following: false)),
            _statDivider(),
            _stat('Following', p.following,
                onTap: () => _openFollow(following: true)),
            _statDivider(),
            _stat('Reposts', p.reposts),
          ],
        ),
      );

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

  Widget _statDivider() => Container(
        width: 1,
        height: 34,
        color: _line,
      );

  Widget _postTile(FeedPost p) => Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _line),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.03),
                blurRadius: 12,
                offset: const Offset(0, 4)),
          ],
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => PostDetailPage(post: p))),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if ((p.replyContent ?? '').isNotEmpty) ...[
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(10),
                    border: const Border(
                        left: BorderSide(color: AppColors.primary, width: 3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('REPLIED',
                          style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary,
                              letterSpacing: 0.5)),
                      const SizedBox(height: 3),
                      Text(p.replyContent!,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12.5, color: _ink)),
                    ],
                  ),
                ),
              ],
              Text(p.title,
                  style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: _ink)),
              if ((p.content ?? '').isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(p.content!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, color: _muted)),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  _miniStat(Icons.thumb_up_alt_rounded, p.clapCount),
                  const SizedBox(width: 14),
                  _miniStat(Icons.repeat_rounded, p.repostCount),
                  const SizedBox(width: 14),
                  _miniStat(Icons.chat_bubble_outline_rounded, p.commentCount),
                ],
              ),
            ],
          ),
        ),
      );

  Widget _miniStat(IconData icon, int v) => Row(
        children: [
          Icon(icon, size: 14, color: _muted),
          const SizedBox(width: 4),
          Text('$v',
              style: const TextStyle(fontSize: 12, color: _muted)),
        ],
      );

  Widget _stat(String label, int v, {VoidCallback? onTap}) => Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            child: Column(
              children: [
                Text('$v',
                    style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: _ink)),
                const SizedBox(height: 2),
                Text(label,
                    style: const TextStyle(fontSize: 11.5, color: _muted)),
              ],
            ),
          ),
        ),
      );

  Widget _chip(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.primary.withOpacity(0.08),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: AppColors.primary.withOpacity(0.15)),
        ),
        child: Text(t,
            style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.primary,
                fontWeight: FontWeight.w700)),
      );

  Widget _skeleton() => Shimmer.fromColors(
        baseColor: const Color(0xFFEDEFF6),
        highlightColor: const Color(0xFFF7F8FC),
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: _box(double.infinity, 168, 24),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    _box(84, 84, 42),
                    const Spacer(),
                    _box(110, 42, 14),
                  ]),
                  const SizedBox(height: 14),
                  _box(160, 20, 6),
                  const SizedBox(height: 10),
                  _box(120, 14, 6),
                  const SizedBox(height: 16),
                  _box(double.infinity, 64, 20),
                ],
              ),
            ),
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
