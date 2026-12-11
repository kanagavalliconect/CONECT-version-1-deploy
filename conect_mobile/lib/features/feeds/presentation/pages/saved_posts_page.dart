import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../../../../core/theme/theme_tokens.dart';
import '../../../../shared/widgets/app_drawer.dart';
import '../../data/models/post_model.dart';
import '../providers/feeds_provider.dart';

// ✅ A dedicated provider that caches the result
final savedPostsProvider =
    FutureProvider.autoDispose<List<PostModel>>((ref) async {
  return ref.read(feedsProvider.notifier).getSavedPosts();
});

class SavedPostsPage extends ConsumerWidget {
  const SavedPostsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider); // ✅ theme tokens
    final savedAsync = ref.watch(savedPostsProvider);
    final isWide = MediaQuery.of(context).size.width > 800;
    return Scaffold(
      backgroundColor: t.background,
      drawer: const AppDrawer(),
      appBar: AppBar(
        backgroundColor: t.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: Builder(
          builder: (drawerContext) => IconButton(
            tooltip: 'Open menu',
            onPressed: () => Scaffold.of(drawerContext).openDrawer(),
            icon: const Icon(Icons.menu_rounded, color: Colors.white),
          ),
        ),
        title: const Text(
          'Saved Posts',
          style: TextStyle(color: Colors.white),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh saved posts',
            onPressed: () => ref.invalidate(savedPostsProvider),
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
          ),
        ],
      ),
      body: savedAsync.when(
        loading: () => Center(
          child: CircularProgressIndicator(color: t.primary),
        ),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.error_outline, size: 42, color: t.danger),
                const SizedBox(height: 12),
                Text(
                  'Failed to load saved posts',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: t.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$e',
                  style: TextStyle(fontSize: 12, color: t.textMuted),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => ref.invalidate(savedPostsProvider),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (posts) {
          if (posts.isEmpty) {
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
                      child: Icon(Icons.bookmark_border,
                          size: 48, color: t.primary),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'No saved posts yet',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: t.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Tap the bookmark icon on any post to save it here.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: t.textMuted),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            itemCount: posts.length,
            itemBuilder: (_, i) {
              Widget card = _SavedPostCard(post: posts[i]);

              // Center on web
              if (isWide) {
                card = Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: card,
                  ),
                );
              }

              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: card,
              );
            },
          );
        },
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// REUSABLE SAVED POST CARD
// ─────────────────────────────────────────────────────────────
class _SavedPostMedia extends StatefulWidget {
  final String url;
  final ThemeTokens theme;

  const _SavedPostMedia({super.key, required this.url, required this.theme});

  @override
  State<_SavedPostMedia> createState() => _SavedPostMediaState();
}

class _SavedPostMediaState extends State<_SavedPostMedia> {
  VideoPlayerController? _controller;
  bool _failed = false;

  String get _url => widget.url.trim();

  bool get _isVideo {
    final lower = _url.toLowerCase();
    final path = Uri.tryParse(_url)?.path.toLowerCase() ?? lower;
    return lower.startsWith('data:video/') ||
        path.endsWith('.mp4') ||
        path.endsWith('.mov') ||
        path.endsWith('.webm') ||
        path.endsWith('.avi');
  }

  @override
  void initState() {
    super.initState();
    if (_isVideo) _initializeVideo();
  }

  Future<void> _initializeVideo() async {
    if (_url.toLowerCase().startsWith('data:video/')) {
      _failed = true;
      return;
    }

    final controller = VideoPlayerController.networkUrl(Uri.parse(_url));
    _controller = controller;
    try {
      await controller.initialize();
      await controller.setLooping(true);
      if (mounted) setState(() {});
    } catch (_) {
      await controller.dispose();
      if (!mounted) return;
      setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _togglePlayback(VideoPlayerController controller) async {
    if (controller.value.isPlaying) {
      await controller.pause();
    } else {
      await controller.play();
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    if (!_isVideo) {
      if (_url.toLowerCase().startsWith('data:image/')) {
        try {
          return Image.memory(
            base64Decode(_url.split(',').last),
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _mediaError(theme),
          );
        } catch (_) {
          return _mediaError(theme);
        }
      }
      return Image.network(
        _url,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _mediaError(theme),
        loadingBuilder: (context, child, progress) => progress == null
            ? child
            : Container(
                color: theme.surfaceAlt,
                child: Center(
                  child: CircularProgressIndicator(
                    color: theme.primary,
                    value: progress.expectedTotalBytes == null
                        ? null
                        : progress.cumulativeBytesLoaded /
                            progress.expectedTotalBytes!,
                  ),
                ),
              ),
      );
    }

    final controller = _controller;
    return Stack(
      fit: StackFit.expand,
      alignment: Alignment.center,
      children: [
        if (_failed)
          _mediaError(theme)
        else if (controller != null && controller.value.isInitialized)
          VideoPlayer(controller)
        else
          Container(
            color: theme.surfaceAlt,
            child: Center(
              child: CircularProgressIndicator(color: theme.primary),
            ),
          ),
        if (!_failed &&
            controller != null &&
            controller.value.isInitialized)
          Center(
            child: IconButton.filledTonal(
              tooltip:
                  controller.value.isPlaying ? 'Pause video' : 'Play video',
              onPressed: () => _togglePlayback(controller),
              icon: Icon(
                controller.value.isPlaying
                    ? Icons.pause_rounded
                    : Icons.play_arrow_rounded,
              ),
            ),
          ),
      ],
    );
  }

  Widget _mediaError(ThemeTokens theme) => Container(
        color: theme.surfaceAlt,
        child: Center(
          child: Icon(Icons.broken_image_outlined, color: theme.textMuted),
        ),
      );
}

class _SavedPostCard extends ConsumerWidget {
  final PostModel post;
  const _SavedPostCard({required this.post});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider); // ✅ theme tokens
    final p = post;
    final cardBorder = Color.lerp(t.border, t.surface, 0.45) ?? t.border;

    return Container(
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Ribbon + Author Row
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 4,
                height: 60,
                decoration: BoxDecoration(
                  color: _categoryColor(t, p.category),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: t.primary.withOpacity(0.1),
                        child: Text(
                          p.authorName.isNotEmpty
                              ? p.authorName[0].toUpperCase()
                              : '?',
                          style: TextStyle(
                            fontSize: 14,
                            color: t.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.authorName,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                                color: t.textPrimary,
                              ),
                            ),
                            Text(
                              _roleLabel(p.authorRole),
                              style: TextStyle(
                                fontSize: 11,
                                color: t.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Unsave button
                      IconButton(
                        icon: Icon(Icons.bookmark, color: t.primary, size: 22),
                        tooltip: 'Unsave',
                        onPressed: () async {
                          await ref
                              .read(feedsProvider.notifier)
                              .toggleSave(p.id);
                          ref.invalidate(savedPostsProvider);
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // Title
          if (p.title != null && p.title!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _categoryColor(t, p.category).withOpacity(0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  p.title!.toUpperCase(),
                  style: TextStyle(
                    color: _categoryColor(t, p.category),
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),

          // Content
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
            child: Text(
              p.content,
              style: TextStyle(
                fontSize: 14,
                height: 1.5,
                color: t.textPrimary,
              ),
            ),
          ),

          // Hashtags
          if (p.hashtags != null && p.hashtags!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: p.hashtags!
                    .split(RegExp(r'\s+'))
                    .where((h) => h.isNotEmpty)
                    .map((h) => Text(
                          h,
                          style: TextStyle(
                            color: t.primary,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ))
                    .toList(),
              ),
            ),

          // ✅ IMAGE / VIDEO
          if (p.mediaUrl != null && p.mediaUrl!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: _SavedPostMedia(
                    key: ValueKey(p.mediaUrl),
                    url: p.mediaUrl!,
                    theme: t,
                  ),
                ),
              ),
            ),

          const SizedBox(height: 12),
        ],
      ),
    );
  }

  // ✅ takes t so it works with the theme token object
  Color _categoryColor(dynamic t, String cat) => switch (cat.toUpperCase()) {
        'ACHIEVEMENTS' => t.warning,
        'EVENTS' => t.accent,
        'SPORTS' => t.orange,
        'ACADEMIC' => t.purple,
        _ => t.primary,
      };

  String _roleLabel(String role) => switch (role.toUpperCase()) {
        'TEACHER' => 'Teacher',
        'ADMIN' => 'Admin',
        'SUPER_ADMIN' => 'Super Admin',
        'PARENT' => 'Parent',
        _ => 'Student',
      };
}
