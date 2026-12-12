
import 'package:dio/dio.dart';
import 'dart:typed_data';

import '../../../core/network/dio_client.dart';

class AboutSchoolRepository {
  final Dio _dio = DioClient.instance.client;

  Future<String> uploadImage({
    required Uint8List bytes,
    required String filename,
  }) async {
    try {
      final response = await _dio.post(
        '/about-school/upload-image',
        data: FormData.fromMap({
          'file': MultipartFile.fromBytes(bytes, filename: filename),
        }),
      );
      final data = Map<String, dynamic>.from(response.data);
      final url = data['publicUrl']?.toString();
      if (url == null || url.isEmpty) {
        throw Exception('Image upload returned no URL.');
      }
      return url;
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  // GET /about-school
  Future<Map<String, dynamic>> getAboutSchool() async {
    try {
      final response = await _dio.get('/about-school');
      return Map<String, dynamic>.from(response.data);
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  // PUT /about-school
  Future<Map<String, dynamic>> updateAboutSchool({
    String? introduction,
    String? history,
    String? vision,
    String? mission,
  }) async {
    try {
      final response = await _dio.put(
        '/about-school',
        data: {
          'introduction': introduction,
          'history': history,
          'vision': vision,
          'mission': mission,
        },
      );

      return Map<String, dynamic>.from(response.data);
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  // POST /about-school/leaders
  Future<Map<String, dynamic>> saveLeader({
    required String role,
    required String name,
    String? designation,
    String? photoUrl,
    String? biography,
    int displayOrder = 0,
  }) async {
    try {
      final response = await _dio.post(
        '/about-school/leaders',
        data: {
          'role': role,
          'name': name,
          'designation': designation,
          'photoUrl': photoUrl,
          'biography': biography,
          'displayOrder': displayOrder,
        },
      );

      return Map<String, dynamic>.from(response.data);
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  // DELETE /about-school/leaders/:id
  Future<void> deleteLeader(String id) async {
    try {
      await _dio.delete('/about-school/leaders/$id');
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  // POST /about-school/achievements
  Future<Map<String, dynamic>> addAchievement({
    required String title,
    String? description,
    String? imageUrl,
  }) async {
    try {
      final response = await _dio.post(
        '/about-school/achievements',
        data: {
          'title': title,
          'description': description,
          'imageUrl': imageUrl,
        },
      );

      return Map<String, dynamic>.from(response.data);
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  // PATCH /about-school/achievements/:id
  Future<Map<String, dynamic>> updateAchievement({
    required String id,
    required String title,
    String? description,
    String? imageUrl,
  }) async {
    try {
      final response = await _dio.patch(
        '/about-school/achievements/$id',
        data: {
          'title': title,
          'description': description,
          'imageUrl': imageUrl,
        },
      );

      return Map<String, dynamic>.from(response.data);
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  // DELETE /about-school/achievements/:id
  Future<void> deleteAchievement(String id) async {
    try {
      await _dio.delete('/about-school/achievements/$id');
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  // POST /about-school/facilities
  Future<Map<String, dynamic>> addFacility({
    required String name,
    String? description,
    String? imageUrl,
  }) async {
    try {
      final response = await _dio.post(
        '/about-school/facilities',
        data: {
          'name': name,
          'description': description,
          'imageUrl': imageUrl,
        },
      );

      return Map<String, dynamic>.from(response.data);
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  // DELETE /about-school/facilities/:id
  Future<void> deleteFacility(String id) async {
    try {
      await _dio.delete('/about-school/facilities/$id');
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  // PATCH /about-school/publish
  Future<Map<String, dynamic>> publishAboutSchool({
    required bool isPublished,
  }) async {
    try {
      final response = await _dio.patch(
        '/about-school/publish',
        data: {
          'isPublished': isPublished,
        },
      );

      return Map<String, dynamic>.from(response.data);
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }
}
