
import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';

class DisciplineRepository {
  final Dio _dio = DioClient.instance.client;

  /// Load students assigned to the logged-in teacher.
  Future<List<Map<String, dynamic>>> getTeacherStudents() async {
    try {
      final response = await _dio.get('/discipline/students');

      dynamic data = response.data;

      if (data is Map && data['data'] != null) {
        data = data['data'];
      }

      if (data is! List) {
        throw const FormatException(
          'Invalid discipline students response',
        );
      }

      return data
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
    } on DioException catch (error) {
      _logError('GET TEACHER STUDENTS', error);
      rethrow;
    }
  }


  /// Load all discipline reports for the administrator.
  Future<List<Map<String, dynamic>>> getAdminReports() async {
    try {
      final response = await _dio.get('/discipline/admin');

      dynamic data = response.data;

      if (data is Map && data['data'] != null) {
        data = data['data'];
      }

      if (data is! List) {
        throw const FormatException('Invalid admin reports response');
      }

      return data
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
    } on DioException catch (error) {
      _logError('GET ADMIN DISCIPLINE REPORTS', error);
      rethrow;
    }
  }

  /// Approve a pending discipline report.
  Future<void> approveReport({
    required String reportId,
    String? adminRemarks,
  }) async {
    try {
      await _dio.patch(
        '/discipline/$reportId/approve',
        data: {
          'adminRemarks': adminRemarks,
        },
      );
    } on DioException catch (error) {
      _logError('APPROVE DISCIPLINE REPORT', error);
      rethrow;
    }
  }

  /// Reject a pending discipline report.
  Future<void> rejectReport({
    required String reportId,
    required String adminRemarks,
  }) async {
    try {
      await _dio.patch(
        '/discipline/$reportId/reject',
        data: {
          'adminRemarks': adminRemarks,
        },
      );
    } on DioException catch (error) {
      _logError('REJECT DISCIPLINE REPORT', error);
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> getMyDisciplineReports() async {
  try {
    final response = await _dio.get('/discipline/my');

    dynamic data = response.data;

    if (data is Map && data['data'] != null) {
      data = data['data'];
    }

    if (data is! List) {
      throw const FormatException(
        'Invalid discipline reports response',
      );
    }

    return data
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  } on DioException catch (error) {
    _logError('GET MY DISCIPLINE REPORTS', error);
    rethrow;
  }
}

  Future<List<Map<String, dynamic>>> getTeacherReports() async {
    try {
      final response = await _dio.get('/discipline/teacher');
      dynamic data = response.data;

      if (data is Map && data['data'] != null) {
        data = data['data'];
      }

      if (data is! List) {
        throw const FormatException('Invalid teacher reports response');
      }

      return data
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
    } on DioException catch (error) {
      _logError('GET TEACHER DISCIPLINE REPORTS', error);
      rethrow;
    }
  }

  Future<void> respondToReport({
    required String reportId,
    required String status,
    required String message,
  }) async {
    try {
      await _dio.patch(
        '/discipline/$reportId/parent-response',
        data: {
          'status': status,
          'message': message,
        },
      );
    } on DioException catch (error) {
      _logError('SUBMIT PARENT DISCIPLINE RESPONSE', error);
      rethrow;
    }
  }


  /// Submit a discipline report.
  Future<Map<String, dynamic>> submitReport({
    required String studentId,
    required String photoUrl,
    String? photoPublicId,
    required String reason,
    String? description,
  }) async {
    try {
      final response = await _dio.post(
        '/discipline',
        data: {
          'studentId': studentId,
          'photoUrl': photoUrl,
          'photoPublicId': photoPublicId,
          'reason': reason,
          'description': description,
        },
      );

      if (response.data is Map) {
        return Map<String, dynamic>.from(response.data);
      }

      return {'success': true};
    } on DioException catch (error) {
      _logError('SUBMIT DISCIPLINE REPORT', error);
      rethrow;
    }
  }

  void _logError(String operation, DioException error) {
    print('========== $operation ERROR ==========');
    print('URL: ${error.requestOptions.uri}');
    print('Status: ${error.response?.statusCode}');
    print('Response: ${error.response?.data}');
    print('Message: ${error.message}');
    print('======================================');
  }
}
