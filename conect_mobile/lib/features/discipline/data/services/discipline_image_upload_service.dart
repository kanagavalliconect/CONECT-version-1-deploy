
import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/network/dio_client.dart';

class DisciplineImageUploadService {
  static final Dio _dio = DioClient.instance.client;

  static Future<Map<String, dynamic>> uploadImage({
    required XFile image,
    required void Function(double progress) onProgress,
  }) async {
    try {
      final bytes = await image.readAsBytes();

      if (bytes.isEmpty) {
        throw Exception('Selected image is empty');
      }

      final formData = FormData.fromMap({
        'file': MultipartFile.fromBytes(
          bytes,
          filename: image.name,
        ),
      });

      final response = await _dio.post(
        '/discipline/upload-image',
        data: formData,
        onSendProgress: (sent, total) {
          if (total > 0) {
            onProgress(sent / total);
          }
        },
      );

      final data = response.data;

      if (data is! Map || data['publicUrl'] == null) {
        throw Exception('Invalid image upload response');
      }

      return Map<String, dynamic>.from(data);
    } on DioException catch (error) {
      print('Discipline image upload failed');
      print('URL: ${error.requestOptions.uri}');
      print('Status: ${error.response?.statusCode}');
      print('Response: ${error.response?.data}');
      rethrow;
    }
  }
}
