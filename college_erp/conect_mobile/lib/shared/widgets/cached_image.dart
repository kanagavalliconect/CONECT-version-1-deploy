import 'package:flutter/material.dart';

/// Network image that decodes at its rendered size via [Image.cacheWidth]/
/// [Image.cacheHeight] (derived from the layout constraints x device pixel
/// ratio). This avoids decoding full-resolution bitmaps on the UI thread,
/// which is the main cause of scroll jank on image-heavy screens.
///
/// Falls back to the raw constraint size when an explicit width/height is not
/// finite (e.g. `double.infinity`), and caps the decode dimension to
/// [maxCacheDimension] to bound memory use.
class CachedImage extends StatelessWidget {
  const CachedImage(
    this.url, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.errorBuilder,
    this.loadingBuilder,
    this.placeholder,
    this.maxCacheDimension = 2048,
  });

  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final ImageErrorWidgetBuilder? errorBuilder;
  final ImageLoadingBuilder? loadingBuilder;

  /// Shown while loading and on error when no explicit builder is supplied.
  final Widget? placeholder;
  final int maxCacheDimension;

  static double? _resolve(double? passed, double constraint) {
    if (passed != null && passed.isFinite) return passed;
    if (constraint.isFinite) return constraint;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.of(context).devicePixelRatio;
    return LayoutBuilder(
      builder: (context, constraints) {
        final logicalW = _resolve(width, constraints.maxWidth);
        final logicalH = _resolve(height, constraints.maxHeight);
        final cacheWidth =
            logicalW != null && logicalW > 0 ? (logicalW * dpr).round().clamp(1, maxCacheDimension) : null;
        final cacheHeight =
            logicalH != null && logicalH > 0 ? (logicalH * dpr).round().clamp(1, maxCacheDimension) : null;

        return Image.network(
          url,
          width: width,
          height: height,
          fit: fit,
          cacheWidth: cacheWidth,
          cacheHeight: cacheHeight,
          loadingBuilder:
              loadingBuilder ?? (context, child, progress) {
            if (progress == null) return child;
            return placeholder ?? SizedBox(width: width, height: height);
          },
          errorBuilder: errorBuilder ??
              (context, error, stack) =>
                  placeholder ?? SizedBox(width: width, height: height),
        );
      },
    );
  }
}