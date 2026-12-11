import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/network/dio_client.dart';
import '../models/admission_evaluation_model.dart';

class AdmissionEvaluationApi {
  final Dio _dio = DioClient.instance.client;

  static const String _adminBase = '/admin/admissions';
  static const String _teacherBase = '/teacher/admissions';

  // Extract evaluation list from different API response formats.
  List<dynamic> _extractList(dynamic response) {
    if (response is List) {
      return response;
    }

    if (response is Map) {
      if (response['data'] is List) {
        return response['data'] as List;
      }

      if (response['items'] is List) {
        return response['items'] as List;
      }

      if (response['evaluations'] is List) {
        return response['evaluations'] as List;
      }

      // Handle nested data response.
      if (response['data'] is Map) {
        return _extractList(response['data']);
      }
    }

    return [];
  }

  // Get evaluations for a particular application.
  Future<List<AdmissionEvaluationModel>> getApplicationEvaluations(
    String applicationId,
  ) async {
    try {
      final response = await _dio.get(
        '$_adminBase/applications/$applicationId/evaluations',
      );

      debugPrint('========== APPLICATION EVALUATIONS ==========');
      debugPrint('Application ID: $applicationId');
      debugPrint('Status Code: ${response.statusCode}');
      debugPrint('Response: ${response.data}');
      debugPrint('==============================================');

      return _extractList(response.data)
          .whereType<Map>()
          .map(
            (item) => AdmissionEvaluationModel.fromJson(
              Map<String, dynamic>.from(item),
            ),
          )
          .toList();
    } catch (e, stackTrace) {
      debugPrint('GET APPLICATION EVALUATIONS ERROR: $e');
      debugPrint('STACK TRACE: $stackTrace');
      rethrow;
    }
  }

  // Get evaluations assigned to the logged-in teacher.
  Future<List<AdmissionEvaluationModel>> getMyEvaluations() async {
    try {
      final response = await _dio.get(
        '$_teacherBase/my-evaluations',
      );

      debugPrint('========== MY EVALUATIONS ==========');
      debugPrint('Status Code: ${response.statusCode}');
      debugPrint('Response: ${response.data}');
      debugPrint('====================================');

      return _extractList(response.data)
          .whereType<Map>()
          .map(
            (item) => AdmissionEvaluationModel.fromJson(
              Map<String, dynamic>.from(item),
            ),
          )
          .toList();
    } catch (e, stackTrace) {
      debugPrint('GET MY EVALUATIONS ERROR: $e');
      debugPrint('STACK TRACE: $stackTrace');
      rethrow;
    }
  }

  // Submit a new admission evaluation.
  Future<AdmissionEvaluationModel> submitEvaluation({
    required String applicationId,
    required String evaluationType,
    required String decision,
    double? marks,
    double? maxMarks,
    String? remarks,
  }) async {
    const allowedTeacherDecisions = {
      'PENDING',
      'RECOMMENDED',
      'NOT_RECOMMENDED',
    };

    if (!allowedTeacherDecisions.contains(decision)) {
      throw ArgumentError(
        'Teachers cannot submit this admission decision.',
      );
    }

    final requestData = {
      'evaluationType': evaluationType,
      'decision': decision,
      if (marks != null) 'marks': marks,
      if (maxMarks != null) 'maxMarks': maxMarks,
      if (remarks != null && remarks.trim().isNotEmpty)
        'remarks': remarks.trim(),
    };

    debugPrint('');
    debugPrint('========== SUBMIT ADMISSION EVALUATION ==========');
    debugPrint('Application ID: $applicationId');
    debugPrint('Request URL: $_teacherBase/applications/$applicationId/evaluations');
    debugPrint('Request Method: POST');
    debugPrint('Request Data: $requestData');
    debugPrint('=================================================');

    try {
      final response = await _dio.post(
        '$_teacherBase/applications/$applicationId/evaluations',
        data: requestData,
      );

      final data = response.data;

      debugPrint('');
      debugPrint('========== EVALUATION RESPONSE ==========');
      debugPrint('HTTP Status: ${response.statusCode}');
      debugPrint('Response Type: ${data.runtimeType}');
      debugPrint('Response Body: $data');
      debugPrint('=========================================');

      if (data is Map) {
        // Handle { data: { ...evaluation } }
        final result = data['data'];

        if (result is Map) {
          final evaluation = AdmissionEvaluationModel.fromJson(
            Map<String, dynamic>.from(result),
          );

          debugPrint('Evaluation parsed successfully.');
          debugPrint('Evaluation ID: ${evaluation.id}');

          return evaluation;
        }

        // Handle { ...evaluation }
        if (data.containsKey('id')) {
          final evaluation = AdmissionEvaluationModel.fromJson(
            Map<String, dynamic>.from(data),
          );

          debugPrint('Evaluation parsed successfully.');
          debugPrint('Evaluation ID: ${evaluation.id}');

          return evaluation;
        }
      }

      debugPrint('INVALID EVALUATION RESPONSE FORMAT: $data');

      throw FormatException(
        'Invalid evaluation response from server: $data',
      );
    } on DioException catch (e, stackTrace) {
      debugPrint('');
      debugPrint('========== EVALUATION API ERROR ==========');
      debugPrint('Error Type: ${e.type}');
      debugPrint('Error Message: ${e.message}');
      debugPrint('HTTP Status: ${e.response?.statusCode}');
      debugPrint('Response Data: ${e.response?.data}');
      debugPrint('Request URL: ${e.requestOptions.uri}');
      debugPrint('Request Data: ${e.requestOptions.data}');
      debugPrint('Stack Trace: $stackTrace');
      debugPrint('==========================================');

      rethrow;
    } catch (e, stackTrace) {
      debugPrint('');
      debugPrint('========== EVALUATION SUBMISSION ERROR ==========');
      debugPrint('Error: $e');
      debugPrint('Error Type: ${e.runtimeType}');
      debugPrint('Stack Trace: $stackTrace');
      debugPrint('================================================');

      rethrow;
    }
  }
}