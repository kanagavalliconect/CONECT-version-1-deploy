import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// Shows a decoded frame from the video itself, so uploaded clips do not need
/// a separate thumbnail object to appear in Gallery.
class GalleryVideoPreview extends StatefulWidget {
  final String url;
  final Color backgroundColor;
  const GalleryVideoPreview({
    super.key,
    required this.url,
    this.backgroundColor = const Color(0xFF0F172A),
  });

  @override
  State<GalleryVideoPreview> createState() => _GalleryVideoPreviewState();
}

class _GalleryVideoPreviewState extends State<GalleryVideoPreview> {
  VideoPlayerController? _controller;
  bool _ready = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _loadPreview();
  }

  Future<void> _loadPreview() async {
    final controller = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _controller = controller;
    try {
      await controller.initialize();
      await controller.setVolume(0);
      await controller.play();
      if (mounted) setState(() => _ready = true);
      // Decode a real frame, then leave a still preview to keep the gallery
      // quiet and avoid running many videos while scrolling.
      await Future<void>.delayed(const Duration(milliseconds: 700));
      if (mounted && controller.value.isPlaying) await controller.pause();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    unawaited(_controller?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return ColoredBox(
      color: widget.backgroundColor,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_ready && controller != null && controller.value.size.width > 0)
            ClipRect(
              child: FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: controller.value.size.width,
                  height: controller.value.size.height,
                  child: VideoPlayer(controller),
                ),
              ),
            )
          else if (!_failed)
            const Center(
              child: SizedBox(
                width: 25,
                height: 25,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Colors.white70,
                ),
              ),
            )
          else
            const Center(
              child: Icon(Icons.movie_outlined,
                  size: 42, color: Colors.white70),
            ),
          Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.42),
                shape: BoxShape.circle,
              ),
              child: const Padding(
                padding: EdgeInsets.all(8),
                child: Icon(Icons.play_arrow_rounded,
                    color: Colors.white, size: 25),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
