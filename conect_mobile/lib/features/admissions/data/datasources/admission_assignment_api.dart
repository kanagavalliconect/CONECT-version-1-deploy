import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';
import '../models/admission_assignment_model.dart';
import '../models/admission_teacher_model.dart';

class AdmissionAssignmentApi {
  final Dio _dio = DioClient.instance.client;

  // Keep endpoint paths centralized.
  static const String _adminBase = '/admin/admissions';
  static const String _teacherBase = '/teacher/admissions';

  List<dynamic> _extractList(dynamic response) {
    if (response is List) return response;

    if (response is Map<String, dynamic>) {
      if (response['data'] is List) {
        return response['data'] as List;
      }

      if (response['items'] is List) {
        return response['items'] as List;
      }

      if (response['assignments'] is List) {
        return response['assignments'] as List;
      }

      if (response['teachers'] is List) {
        return response['teachers'] as List;
      }
    }

    return [];
  }

  // Get available teachers for the current institution.
  Future<List<AdmissionTeacherModel>> getTeachers() async {
    final response = await _dio.get(
      '$_adminBase/teachers',
    );

    return _extractList(response.data)
        .whereType<Map>()
        .map(
          (item) => AdmissionTeacherModel.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();
  }

  // Get assignments for one admission application.
  Future<List<AdmissionAssignmentModel>> getApplicationAssignments(
    String applicationId,
  ) async {
    final response = await _dio.get(
      '$_adminBase/applications/$applicationId/assignments',
    );

    return _extractList(response.data)
        .whereType<Map>()
        .map(
          (item) => AdmissionAssignmentModel.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();
  }

  // Assign a teacher to an application.
  Future<void> assignTeacher({
    required String applicationId,
    required String teacherId,
    String? remarks,
  }) async {
    await _dio.post(
      '$_adminBase/applications/$applicationId/assign-teacher',
      data: {
        'teacherId': teacherId,
        if (remarks != null && remarks.trim().isNotEmpty)
          'remarks': remarks.trim(),
      },
    );
  }

  // Remove an assignment.
  Future<void> removeAssignment(String assignmentId) async {
    await _dio.delete(
      '$_adminBase/assignments/$assignmentId',
    );
  }

  // Get applications assigned to the logged-in teacher.
  Future<List<AdmissionAssignmentModel>> getMyAssignments() async {
    final response = await _dio.get(
      '$_teacherBase/assignments',
    );

    return _extractList(response.data)
        .whereType<Map>()
        .map(
          (item) => AdmissionAssignmentModel.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();
  }
}