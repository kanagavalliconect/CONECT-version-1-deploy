import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';

class SubstituteAttendanceRepository {
  Dio get _dio => DioClient.instance.client;

  Future<Map<String, dynamic>> adminAssignments(String date) async {
    try {
      final response = await _dio.get('/admin/attendance/substitutes',
          queryParameters: {'date': date});
      return _map(response.data);
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  Future<Map<String, dynamic>> availableTeachers({
    required String classRoomId,
    required String date,
  }) async {
    try {
      final response = await _dio.get(
        '/admin/attendance/substitutes/available',
        queryParameters: {'classRoomId': classRoomId, 'date': date},
      );
      return _map(response.data);
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  Future<void> assign({
    required String classRoomId,
    required String substituteTeacherProfileId,
    required String date,
  }) async {
    try {
      await _dio.post('/admin/attendance/substitutes', data: {
        'classRoomId': classRoomId,
        'substituteTeacherProfileId': substituteTeacherProfileId,
        'date': date,
      });
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  Future<List<Map<String, dynamic>>> teacherAssignments(String date) async {
    try {
      final response = await _dio.get('/teacher/substitute-attendance',
          queryParameters: {'date': date});
      return _list(response.data);
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  Future<Map<String, dynamic>> roster(String assignmentId) async {
    try {
      final response = await _dio
          .get('/teacher/substitute-attendance/$assignmentId/students');
      return _map(response.data);
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  Future<Map<String, dynamic>> mark({
    required String assignmentId,
    required List<Map<String, String>> records,
  }) async {
    try {
      final response = await _dio.post(
        '/teacher/substitute-attendance/$assignmentId/mark',
        data: {'records': records},
      );
      return _map(response.data);
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  Map<String, dynamic> _map(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

  List<Map<String, dynamic>> _list(dynamic value) => (value as List? ?? [])
      .whereType<Map>()
      .map((item) => Map<String, dynamic>.from(item))
      .toList();
}
