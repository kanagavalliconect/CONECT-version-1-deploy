import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http_parser/http_parser.dart';
import '../../../../core/network/dio_client.dart';

class VideoUploadService {
  /// Uploads a video file to the backend, which streams it to Cloudinary.
  /// Returns the public URL and preserves server errors for the composer UI.
  static Future<String> uploadVideo({
    required PlatformFile file,
    required void Function(double progress) onProgress,
    bool schoolOnly = false,
  }) async {
    try {
      final contentType = schoolOnly ? _videoContentType(file.extension) : null;
      // Keep mobile uploads file-backed so large videos are streamed from disk
      // instead of being copied into memory before the request starts.
      final MultipartFile multipart;
      if (kIsWeb) {
        final bytes = file.bytes;
        if (bytes == null) throw Exception('Web requires file bytes');
        multipart = MultipartFile.fromBytes(
          bytes,
          filename: file.name,
          contentType: contentType,
        );
      } else {
        final path = file.path;
        if (path == null)
          throw Exception('The selected video has no file path');
        multipart = await MultipartFile.fromFile(
          path,
          filename: file.name,
          contentType: contentType,
        );
      }

      final formData = FormData.fromMap({
        'file': multipart,
      });

      // Send to NestJS backend — it streams to Cloudinary
      final response = await DioClient.instance.client.post(
        '/feeds/upload-video',
        data: formData,
        onSendProgress: (sent, total) {
          if (total > 0) {
            onProgress(sent / total);
          }
        },
      );

      final data = response.data;
      final url = data is Map ? data['publicUrl']?.toString() : null;
      if (url == null || url.isEmpty) {
        throw StateError('Video upload did not return a public URL.');
      }
      return url;
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  static MediaType? _videoContentType(String? rawExtension) {
    switch (rawExtension?.toLowerCase()) {
      case 'mp4':
        return MediaType('video', 'mp4');
      case 'mov':
        return MediaType('video', 'quicktime');
      case 'webm':
        return MediaType('video', 'webm');
      case 'avi':
        return MediaType('video', 'x-msvideo');
      default:
        return null;
    }
  }
}
