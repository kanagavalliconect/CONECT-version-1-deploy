import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../../../core/network/dio_client.dart';
import '../../data/models/post_model.dart';

class SharedPostPage extends StatefulWidget {
  final String postId;

  const SharedPostPage({super.key, required this.postId});

  @override
  State<SharedPostPage> createState() => _SharedPostPageState();
}

class _SharedPostPageState extends State<SharedPostPage> {
  late Future<PostModel> _postFuture;

  @override
  void initState() {
    super.initState();
    _postFuture = _loadPost();
  }

  Future<PostModel> _loadPost() async {
    final response =
        await DioClient.instance.client.get('/feeds/${widget.postId}');
    return PostModel.fromJson(Map<String, dynamic>.from(response.data as Map));
  }

  bool _isVideo(String url) =>
      RegExp(r'\.(mp4|mov|m4v|webm)(\?|$)', caseSensitive: false).hasMatch(url);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
        title: const Text('Shared post'),
      ),
      body: FutureBuilder<PostModel>(
        future: _postFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: const CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  snapshot.error?.toString() ?? 'This post is unavailable.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final post = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            backgroundImage: post.authorAvatarUrl == null
                                ? null
                                : NetworkImage(post.authorAvatarUrl!),
                            child: post.authorAvatarUrl == null
                                ? Text(post.authorName.isEmpty
                                    ? '?'
                                    : post.authorName[0].toUpperCase())
                                : null,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(post.authorName,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium),
                                if (post.schoolName.isNotEmpty)
                                  Text(post.schoolName,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if ((post.title ?? '').trim().isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Text(post.title!,
                            style: Theme.of(context).textTheme.titleLarge),
                      ],
                      if (post.content.trim().isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(post.content,
                            style: Theme.of(context).textTheme.bodyLarge),
                      ],
                      if ((post.mediaUrl ?? '').isNotEmpty) ...[
                        const SizedBox(height: 16),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: _isVideo(post.mediaUrl!)
                              ? _SharedVideo(url: post.mediaUrl!)
                              : Image.network(
                                  post.mediaUrl!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => const SizedBox(
                                    height: 180,
                                    child: const Center(
                                        child: const Icon(
                                            Icons.broken_image_outlined)),
                                  ),
                                ),
                        ),
                      ],
                      if ((post.hashtags ?? '').trim().isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(post.hashtags!,
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.primary)),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SharedVideo extends StatefulWidget {
  final String url;
  const _SharedVideo({required this.url});

  @override
  State<_SharedVideo> createState() => _SharedVideoState();
}

class _SharedVideoState extends State<_SharedVideo> {
  late final VideoPlayerController _controller;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.url))
      ..initialize().then((_) {
        if (mounted) setState(() {});
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_controller.value.isInitialized) {
      return const SizedBox(
        height: 220,
        child: const Center(child: const CircularProgressIndicator()),
      );
    }
    return AspectRatio(
      aspectRatio: _controller.value.aspectRatio,
      child: Stack(
        alignment: Alignment.center,
        children: [
          VideoPlayer(_controller),
          IconButton.filled(
            onPressed: () => setState(() {
              _controller.value.isPlaying
                  ? _controller.pause()
                  : _controller.play();
            }),
            icon: Icon(
                _controller.value.isPlaying ? Icons.pause : Icons.play_arrow),
          ),
        ],
      ),
    );
  }
}
