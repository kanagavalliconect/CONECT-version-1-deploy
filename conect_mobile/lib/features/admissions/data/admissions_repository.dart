
import 'package:dio/dio.dart';

import '../../../core/network/dio_client.dart';

class AdmissionsRepository {
  Dio get _dio => DioClient.instance.client;

  Future<Map<String, dynamic>> createAdmission({
    required Map<String, dynamic> data,
  }) async {
    try {
      final response = await _dio.post(
        '/admin/admissions',
        data: data,
      );
      return _toMap(response.data);
    } on DioException catch (e) {
      throw _getErrorMessage(e);
    }
  }

  Future<Map<String, dynamic>> getDashboard() async {
    try {
      final response = await _dio.get('/admin/admissions/dashboard');
      return _toMap(response.data);
    } on DioException catch (e) {
      throw _getErrorMessage(e);
    }
  }

  Future<List<Map<String, dynamic>>> getAdmissions({
    String? status,
  }) async {
    try {
      final response = await _dio.get(
        '/admin/admissions',
        queryParameters: {
          if (status != null && status.isNotEmpty) 'status': status,
        },
      );

      final data = response.data;

      if (data is List) {
        return data.map((item) => _toMap(item)).toList();
      }

      if (data is Map && data['data'] is List) {
        return (data['data'] as List)
            .map((item) => _toMap(item))
            .toList();
      }

      return [];
    } on DioException catch (e) {
      throw _getErrorMessage(e);
    }
  }

  Future<Map<String, dynamic>> getAdmissionById(String id) async {
    try {
      final response = await _dio.get('/admin/admissions/$id');
      return _toMap(response.data);
    } on DioException catch (e) {
      throw _getErrorMessage(e);
    }
  }

  Future<Map<String, dynamic>> updateAdmissionStatus({
    required String id,
    required String status,
    String? rejectionReason,
  }) async {
    try {
      final response = await _dio.patch(
        '/admin/admissions/$id/status',
        data: {
          'status': status,
          if (rejectionReason != null &&
              rejectionReason.trim().isNotEmpty)
            'rejectionReason': rejectionReason.trim(),
        },
      );

      return _toMap(response.data);
    } on DioException catch (e) {
      throw _getErrorMessage(e);
    }
  }

  Map<String, dynamic> _toMap(dynamic value) {
    if (value is Map<String, dynamic>) {
      return value;
    }

    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }

    return {};
  }

  String _getErrorMessage(DioException error) {
    final responseData = error.response?.data;

    if (responseData is Map) {
      final message = responseData['message'];

      if (message is List) {
        return message.join(', ');
      }

      if (message != null) {
        return message.toString();
      }
    }

    if (error.response?.statusCode == 401) {
      return 'Your session has expired. Please log in again.';
    }

    if (error.response?.statusCode == 403) {
      return 'Only Admin users can access Admission Management.';
    }

    if (error.response?.statusCode == 404) {
      return 'Admission API endpoint was not found.';
    }

    return error.message ?? 'Something went wrong. Please try again.';
  }
}
