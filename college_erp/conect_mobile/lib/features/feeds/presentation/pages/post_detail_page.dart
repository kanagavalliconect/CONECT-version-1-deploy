import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/network/community_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/cached_image.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/feed_api.dart';
import '../../data/feed_models.dart';

class PostDetailPage extends ConsumerStatefulWidget {
  final FeedPost post;
  const PostDetailPage({super.key, required this.post});

  @override
  ConsumerState<PostDetailPage> createState() => _PostDetailPageState();
}

class _PostDetailPageState extends ConsumerState<PostDetailPage> {
  late FeedPost _post;
  final _commentCtrl = TextEditingController();
  bool _loading = true;
  bool _sending = false;
  List<FeedComment> _comments = [];

  String get _myId {
    final id = ref.read(authProvider).user?.id ?? '';
    return _isCollegePost ? id : 'COLLEGE:$id';
  }
  bool get _isCollegePost => _post.source == 'COLLEGE';

  @override
  void initState() {
    super.initState();
    _post = widget.post;
    _load();
  }

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final c = await FeedApi.instance.comments(_post.id, source: _post.source);
      if (mounted) setState(() {
        _comments = c;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _snack('Error: $e');
      }
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  String _full(String path) => path.startsWith('http')
      ? path
      : path.startsWith('data:')
          ? path
      : '${_isCollegePost ? DioClient.origin : CommunityClient.origin}$path';

  Widget _photo(String path, {BoxFit fit = BoxFit.cover, double? height, double? width}) {
    final url = _full(path);
    if (url.toLowerCase().startsWith('data:image/')) {
      try {
        return Image.memory(base64Decode(url.split(',').last), fit: fit,
            height: height, width: width,
            errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_rounded));
      } catch (_) {
        return const Icon(Icons.broken_image_rounded);
      }
    }
    return CachedImage(url, fit: fit, height: height, width: width);
  }

  void _zoomImage(String url) {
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
              child: _photo(url, fit: BoxFit.contain),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _toggleClap() async {
    final on = !_post.clapped;
    setState(() => _post = _copy(_post,
        clapped: on, clapCount: (_post.clapCount + (on ? 1 : -1)).clamp(0, 1 << 30)));
    try {
      final r = await FeedApi.instance.clap(_post.id, on, source: _post.source);
      if (mounted) {
        setState(() => _post = _copy(_post,
            clapped: r['clapped'] == true, clapCount: (r['clapCount'] as num?)?.toInt() ?? _post.clapCount));
      }
    } catch (e) {
      _snack('Error: $e');
    }
  }

  Future<void> _toggleRepost() async {
    final on = !_post.reposted;
    setState(() => _post = _copy(_post,
        reposted: on, repostCount: (_post.repostCount + (on ? 1 : -1)).clamp(0, 1 << 30)));
    try {
      final r = await FeedApi.instance.repost(_post.id, on, source: _post.source);
      if (mounted) {
        setState(() => _post = _copy(_post,
            reposted: r['reposted'] == true, repostCount: (r['repostCount'] as num?)?.toInt() ?? _post.repostCount));
      }
    } catch (e) {
      _snack('Error: $e');
    }
  }

  Future<void> _addComment({String? parentId}) async {
    final text = _commentCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() => _sending = true);
    try {
      await FeedApi.instance.addComment(_post.id, content: text, parentId: parentId, source: _post.source);
      _commentCtrl.clear();
      await _load();
    } catch (e) {
      _snack('Error: $e');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _report() async {
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) {
        final c = TextEditingController();
        return AlertDialog(
          title: const Text('Report post'),
          content: TextField(
            controller: c,
            decoration: const InputDecoration(hintText: 'Reason'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, c.text.trim()),
              child: const Text('Submit'),
            ),
          ],
        );
      },
    );
    if (reason == null || reason.isEmpty) return;
    try {
      await FeedApi.instance.report(_post.id, reason);
      _snack('Reported');
    } catch (e) {
      _snack('Error: $e');
    }
  }

  FeedPost _copy(FeedPost p, {bool? clapped, int? clapCount, bool? reposted, int? repostCount}) =>
      FeedPost(
        id: p.id, collegeId: p.collegeId, authorId: p.authorId, title: p.title,
        content: p.content, category: p.category, imageUrl: p.imageUrl, videoUrl: p.videoUrl,
        isBreaking: p.isBreaking, publishedAt: p.publishedAt, createdAt: p.createdAt,
        updatedAt: p.updatedAt, author: p.author, collegeName: p.collegeName,
        clapCount: clapCount ?? p.clapCount, commentCount: p.commentCount,
        repostCount: repostCount ?? p.repostCount, clapped: clapped ?? p.clapped,
        reposted: reposted ?? p.reposted, isFollowing: p.isFollowing,
        isMe: p.isMe, source: p.source,
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: const Text('Post',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        actions: [
          if (_isCollegePost)
          IconButton(
            icon: const Icon(Icons.flag_outlined),
            tooltip: 'Report',
            onPressed: _report,
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          children: [
          _postCard(),
          const SizedBox(height: 12),
          Row(
            children: [
              _action(Icons.thumb_up_alt_rounded, '${_post.clapCount}',
                  _post.clapped ? AppColors.primary : AppColors.textMuted, _toggleClap),
              const SizedBox(width: 10),
              _action(Icons.repeat_rounded, '${_post.repostCount}',
                  _post.reposted ? AppColors.success : AppColors.textMuted, _toggleRepost),
              const SizedBox(width: 10),
              _action(Icons.chat_bubble_outline_rounded, '${_post.commentCount}',
                  AppColors.accent, () {}),
            ],
          ),
          const SizedBox(height: 18),
          const Text('Comments',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _commentCtrl,
                  decoration: InputDecoration(
                    hintText: 'Add a comment...',
                    filled: true,
                    fillColor: AppColors.surface,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: AppColors.border)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              CircleAvatar(
                backgroundColor: AppColors.primary,
                child: IconButton(
                  icon: _sending
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                  onPressed: _sending
                      ? null
                      : () async {
                          await _addComment(parentId: _replyTarget);
                          _replyTarget = null;
                        },
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_loading)
            const Center(child: CircularProgressIndicator(color: AppColors.primary))
          else if (_comments.isEmpty)
            const Text('No comments yet', style: TextStyle(color: AppColors.textMuted))
          else
            ..._comments.map((c) => _commentTile(c)),
          ],
        ),
      ),
    );
  }

  Widget _postCard() {
    final a = _post.author;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _avatar(a?.avatarUrl, a?.name ?? 'Author'),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  onTap: a != null ? () => context.push('/feed/profile/${a.id}') : null,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(a?.name ?? 'Author',
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: AppColors.textPrimary)),
                      if ((a?.role ?? '').isNotEmpty)
                        Text(_roleLabel(a!.role!),
                            style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(_post.title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
          if ((_post.content ?? '').isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(_post.content!, style: const TextStyle(fontSize: 13.5, color: AppColors.textPrimary)),
          ],
          if ((_post.imageUrl ?? '').isNotEmpty) ...[
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () => _zoomImage(_full(_post.imageUrl!)),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
              child: _photo(_post.imageUrl!, height: 200,
                  width: double.infinity, fit: BoxFit.cover),
              ),
            ),
          ],
          if ((_post.videoUrl ?? '').isNotEmpty) ...[
            const SizedBox(height: 10),
            _VideoTile(url: _full(_post.videoUrl!)),
          ],
        ],
      ),
    );
  }

  Widget _commentTile(FeedComment c) {
    final mine = c.userId == _myId;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _avatar(c.user?.avatarUrl, c.user?.name ?? 'User', 28),
              const SizedBox(width: 8),
              Expanded(
                child: InkWell(
                  onTap: c.userId != null ? () => context.push('/feed/profile/${c.userId}') : null,
                  child: Text(c.user?.name ?? 'User',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: AppColors.textPrimary)),
                ),
              ),
              if (mine && c.canEdit)
                PopupMenuButton<String>(
                  onSelected: (v) async {
                    if (v == 'delete') {
                      await FeedApi.instance.removeComment(c.id, source: _post.source);
                      _load();
                    } else if (v == 'edit') {
                      final ctrl = TextEditingController(text: c.content);
                      final t = await showDialog<String>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Edit comment'),
                          content: TextField(controller: ctrl),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                            FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Save')),
                          ],
                        ),
                      );
                      if (t != null && t.isNotEmpty) {
                        await FeedApi.instance.updateComment(c.id, t, source: _post.source);
                        _load();
                      }
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit')),
                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(c.content, style: const TextStyle(fontSize: 13, color: AppColors.textPrimary)),
          const SizedBox(height: 6),
          if (c.source != 'SCHOOL_NATIVE')
            InkWell(
              onTap: () {
                _commentCtrl.text = '@${c.user?.name ?? ''} ';
                _replyTarget = c.id;
              },
              child: Text('Reply (${c.replyCount})',
                  style: const TextStyle(fontSize: 12, color: AppColors.accent, fontWeight: FontWeight.w700)),
            ),
          ...c.replies.map((r) => Padding(
                padding: const EdgeInsets.only(left: 16, top: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.user?.name ?? 'User',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: AppColors.textPrimary)),
                    Text(r.content, style: const TextStyle(fontSize: 12.5, color: AppColors.textPrimary)),
                  ],
                ),
              )),
        ],
      ),
    );
  }

  String? _replyTarget;

  Widget _action(IconData icon, String label, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.10),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color)),
          ],
        ),
      ),
    );
  }

  Widget _avatar(String? url, String name, [double r = 22]) => CircleAvatar(
        radius: r,
        backgroundColor: AppColors.primary.withOpacity(0.12),
        backgroundImage: (url != null && url.isNotEmpty) ? NetworkImage(url) : null,
        child: (url == null || url.isEmpty)
            ? Text(name.isNotEmpty ? name[0].toUpperCase() : '?',
                style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w800))
            : null,
      );

  String _roleLabel(String r) => switch (r) {
        'COLLEGE_STUDENT' || 'STUDENT' => 'Student',
        'COLLEGE_FACULTY' || 'TEACHER' => 'Teacher',
        'PARENT' => 'Parent',
        'COLLEGE_ADMIN' => 'Admin',
        _ => r,
      };
}

/// Inline video player (plays a network/relative URL, tap to play/pause).
class _VideoTile extends StatefulWidget {
  final String url;
  const _VideoTile({required this.url});

  @override
  State<_VideoTile> createState() => _VideoTileState();
}

class _VideoTileState extends State<_VideoTile> {
  VideoPlayerController? _ctrl;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final c = VideoPlayerController.networkUrl(Uri.parse(widget.url));
      _ctrl = c;
      await c.initialize();
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _ctrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 220,
        width: double.infinity,
        color: Colors.black,
        child: _failed
            ? const Center(
                child: Icon(Icons.videocam_off_rounded,
                    color: Colors.white, size: 40))
            : _ctrl == null || !_ctrl!.value.isInitialized
                ? const Center(
                    child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white)))
                : Stack(
                    alignment: Alignment.center,
                    children: [
                      AspectRatio(
                        aspectRatio: _ctrl!.value.aspectRatio,
                        child: VideoPlayer(_ctrl!),
                      ),
                      AnimatedBuilder(
                        animation: _ctrl!,
                        builder: (_, __) => _ctrl!.value.isPlaying
                            ? const SizedBox.shrink()
                            : _playButton(),
                      ),
                    ],
                  ),
      ),
    );
  }

  Widget _playButton() => GestureDetector(
        onTap: () async {
          await _ctrl!.play();
          setState(() {});
        },
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: const BoxDecoration(
              color: Colors.black54, shape: BoxShape.circle),
          child: const Icon(Icons.play_arrow_rounded,
              color: Colors.white, size: 40),
        ),
      );
}
