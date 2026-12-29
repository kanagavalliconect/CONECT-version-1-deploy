import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// R2's development public domain may not return CORS headers. On Flutter Web,
/// fall back to the browser's cross-origin <img> element; mobile keeps the
/// disk and decoded-image cache for fast repeat viewing.
class GalleryImage extends StatelessWidget {
  final String url;
  final BoxFit fit;
  final Widget placeholder;
  final double? width;
  final double? height;
  final int? memCacheWidth;

  const GalleryImage({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.placeholder = const Center(child: CircularProgressIndicator()),
    this.width,
    this.height,
    this.memCacheWidth,
  });

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) {
      return Image.network(
        url,
        fit: fit,
        width: width,
        height: height,
        webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
        loadingBuilder: (context, child, progress) => progress == null
            ? child
            : SizedBox(width: width, height: height, child: placeholder),
        errorBuilder: (_, __, ___) => placeholder,
      );
    }
    return CachedNetworkImage(
      imageUrl: url,
      fit: fit,
      width: width,
      height: height,
      memCacheWidth: memCacheWidth,
      placeholder: (_, __) => placeholder,
      errorWidget: (_, __, ___) => placeholder,
    );
  }
}
