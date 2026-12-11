import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';

class AdmissionDashboardApi {
  AdmissionDashboardApi();

  Dio get _dio => DioClient.instance.client;

  // This route must match the NestJS dashboard endpoint.
  static const String dashboardEndpoint =
      '/admin/admissions/dashboard';

  Future<Map<String, dynamic>> getDashboard() async {
    try {
      final response = await _dio.get(dashboardEndpoint);

      final dynamic responseData = response.data;

      if (responseData is! Map) {
        throw const FormatException(
          'Invalid admission dashboard response',
        );
      }

      final data = Map<String, dynamic>.from(responseData);

      // Support common API response wrappers.
      final dynamic payload =
          data['data'] ?? data['result'] ?? data;

      if (payload is! Map) {
        throw const FormatException(
          'Admission dashboard data is invalid',
        );
      }

      return Map<String, dynamic>.from(payload);
    } on DioException catch (error) {
      throw Exception(
        error.response?.data?['message'] ??
            error.message ??
            'Unable to load admission dashboard',
      );
    } on FormatException {
      rethrow;
    } catch (error) {
      throw Exception(
        'Failed to load admission dashboard: $error',
      );
    }
  }
}