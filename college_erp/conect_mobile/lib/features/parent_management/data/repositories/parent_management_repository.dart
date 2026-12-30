import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';

/// College-admin management of parent logins (email + password).
/// Parents are `User` rows with role `PARENT`, linked to students in the college.
class ParentManagementRepository {
  Dio get _dio => DioClient.instance.client;

  Future<List<Map<String, dynamic>>> getParentsForStudent(String studentId) async {
    try {
      final res = await _dio.get('/parents/student/$studentId');
      final list = (res.data as List?) ?? const [];
      return list.map((e) => (e as Map).cast<String, dynamic>()).toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Map<String, dynamic>> updateParent(
    String id, {
    String? email,
    String? password,
  }) async {
    try {
      final res = await _dio.patch(
        '/parents/$id',
        data: {
          if (email != null && email.isNotEmpty) 'email': email,
          if (password != null && password.isNotEmpty) 'password': password,
        },
      );
      return (res.data as Map).cast<String, dynamic>();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}

final parentManagementRepositoryProvider =
    Provider<ParentManagementRepository>((ref) => ParentManagementRepository());
