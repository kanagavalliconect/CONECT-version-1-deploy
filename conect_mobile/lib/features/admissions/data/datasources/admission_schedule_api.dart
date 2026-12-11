import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';
import '../models/admission_exam_model.dart';
import '../models/admission_interview_model.dart';

class AdmissionScheduleApi {
  final Dio _dio = DioClient.instance.client;

  static const String _adminBase = '/admin/admissions';
  static const String _teacherBase = '/teacher/admissions';
  static const String _studentBase = '/student/admissions';

  List<dynamic> _extractList(dynamic response) {
    if (response is List) return response;

    if (response is Map<String, dynamic>) {
      if (response['data'] is List) {
        return response['data'] as List;
      }

      if (response['items'] is List) {
        return response['items'] as List;
      }

      if (response['exams'] is List) {
        return response['exams'] as List;
      }

      if (response['interviews'] is List) {
        return response['interviews'] as List;
      }
    }

    return [];
  }

  // ---------------- EXAMINATIONS ----------------

  Future<List<AdmissionExamModel>> getApplicationExams(
    String applicationId,
  ) async {
    final response = await _dio.get(
      '$_adminBase/applications/$applicationId/exams',
    );

    return _extractList(response.data)
        .whereType<Map>()
        .map(
          (item) => AdmissionExamModel.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();
  }

  Future<List<AdmissionExamModel>> getMyTeacherExams() async {
    final response = await _dio.get(
      '$_teacherBase/exams',
    );

    return _extractList(response.data)
        .whereType<Map>()
        .map(
          (item) => AdmissionExamModel.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();
  }

  Future<List<AdmissionExamModel>> getMyStudentExams() async {
    final response = await _dio.get(
      '$_studentBase/exams',
    );

    return _extractList(response.data)
        .whereType<Map>()
        .map(
          (item) => AdmissionExamModel.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();
  }

  Future<void> scheduleExam({
    required String applicationId,
    required String examName,
    required DateTime scheduledAt,
    int? durationMinutes,
    String? venue,
    String? meetingLink,
    String? instructions,
    double maxMarks = 100,
    double? passMarks,
    String? assignedTeacherId,
  }) async {
    await _dio.post(
      '$_adminBase/applications/$applicationId/exams',
      data: {
        'examName': examName,
        'scheduledAt': scheduledAt.toIso8601String(),
        'durationMinutes': durationMinutes,
        'venue': venue,
        'meetingLink': meetingLink,
        'instructions': instructions,
        'maxMarks': maxMarks,
        'passMarks': passMarks,
        'assignedTeacherId': assignedTeacherId,
      },
    );
  }

  Future<void> updateExamStatus({
    required String examId,
    required String status,
  }) async {
    await _dio.patch(
      '$_adminBase/exams/$examId/status',
      data: {'status': status},
    );
  }

  Future<void> submitExamMarks({
    required String examId,
    required double marks,
    String? remarks,
  }) async {
    await _dio.patch(
      '$_teacherBase/exams/$examId/marks',
      data: {
        'marks': marks,
        'remarks': remarks,
      },
    );
  }

  // ---------------- INTERVIEWS ----------------

  Future<List<AdmissionInterviewModel>> getApplicationInterviews(
    String applicationId,
  ) async {
    final response = await _dio.get(
      '$_adminBase/applications/$applicationId/interviews',
    );

    return _extractList(response.data)
        .whereType<Map>()
        .map(
          (item) => AdmissionInterviewModel.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();
  }

  Future<List<AdmissionInterviewModel>> getMyTeacherInterviews() async {
    final response = await _dio.get(
      '$_teacherBase/interviews',
    );

    return _extractList(response.data)
        .whereType<Map>()
        .map(
          (item) => AdmissionInterviewModel.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();
  }

  Future<List<AdmissionInterviewModel>> getMyStudentInterviews() async {
    final response = await _dio.get(
      '$_studentBase/interviews',
    );

    return _extractList(response.data)
        .whereType<Map>()
        .map(
          (item) => AdmissionInterviewModel.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();
  }

  Future<void> scheduleInterview({
    required String applicationId,
    required DateTime scheduledAt,
    int? durationMinutes,
    String? venue,
    String? meetingLink,
    String? instructions,
    String? assignedTeacherId,
  }) async {
    await _dio.post(
      '$_adminBase/applications/$applicationId/interviews',
      data: {
        'scheduledAt': scheduledAt.toIso8601String(),
        'durationMinutes': durationMinutes,
        'venue': venue,
        'meetingLink': meetingLink,
        'instructions': instructions,
        'assignedTeacherId': assignedTeacherId,
      },
    );
  }
}