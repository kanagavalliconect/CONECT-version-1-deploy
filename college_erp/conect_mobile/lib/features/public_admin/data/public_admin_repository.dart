import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';

class PublicAdminRepository {
  Dio get _dio => DioClient.instance.client;

  Future<Map<String, dynamic>> users() async {
    try {
      final res = await _dio.get('/public-admin/users');
      return (res.data as Map).cast<String, dynamic>();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Map<String, dynamic>> posts() async {
    try {
      final res = await _dio.get('/public-admin/posts');
      return (res.data as Map).cast<String, dynamic>();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> setStatus(String id, bool isActive) async {
    try {
      await _dio.patch('/public-admin/users/$id/status',
          data: {'isActive': isActive});
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> deleteUser(String id) async {
    try {
      await _dio.delete('/public-admin/users/$id');
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> deletePost(String id) async {
    try {
      await _dio.delete('/public-admin/posts/$id');
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> warn(String id, String message) async {
    try {
      await _dio.post('/public-admin/users/$id/warn',
          data: {'message': message});
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}

final publicAdminRepositoryProvider = PublicAdminRepository();