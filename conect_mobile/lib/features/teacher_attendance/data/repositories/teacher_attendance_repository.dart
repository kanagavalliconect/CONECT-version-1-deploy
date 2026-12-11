
import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';

class TeacherAttendanceRepository {
  Dio get _dio => DioClient.instance.client;

  Future<Map<String, dynamic>> getSelfAttendance() async {
    try {
      final response = await _dio.get('/teacher/self-attendance');
      return _object(response.data);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Map<String, dynamic>> markSelfAttendance(String status) async {
    try {
      final response = await _dio.post(
        '/teacher/self-attendance',
        data: {'status': status},
      );
      return _object(response.data);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Map<String, dynamic>> checkoutSelfAttendance() async {
    try {
      final response = await _dio.post('/teacher/self-attendance/checkout');
      return _object(response.data);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Map<String, dynamic> _object(dynamic value) {
    if (value is Map) {
      final map = Map<String, dynamic>.from(value);
      if (map['data'] is Map) {
        return Map<String, dynamic>.from(map['data'] as Map);
      }
      return map;
    }
    return {};
  }

  Future<Map<String, dynamic>> getAttendance({
    required String classRoomId,
    required String date,
  }) async {
    try {
      final response = await _dio.get(
        '/teacher/attendance',
        queryParameters: {
          'classRoomId': classRoomId,
          'date': date,
        },
      );
      return _object(response.data);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> saveAttendance({
    required String classRoomId,
    required String date,
    required List<Map<String, dynamic>> records,
  }) async {
    try {
      await _dio.post(
        '/teacher/attendance',
        data: {
          'classRoomId': classRoomId,
          'date': date,
          'records': records,
        },
      );
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Map<String, dynamic>> getAttendanceHistory({
    required String classRoomId,
    required String month,
  }) async {
    try {
      final response = await _dio.get(
        '/teacher/attendance/history',
        queryParameters: {
          'classRoomId': classRoomId,
          'month': month,
        },
      );
      return _object(response.data);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}
