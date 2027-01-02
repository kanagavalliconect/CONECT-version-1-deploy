import 'dart:io';
import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../models/lesson_plan_model.dart';

class LessonPlanRepository {
  Dio get _dio => DioClient.instance.client;

  static const _base = '/lesson-plans';

  Future<List<TeacherAssignmentOption>> getTeacherOptions({
    required String collegeId,
  }) async {
    try {
      final res = await _dio.get('$_base/teacher/options', queryParameters: {
        'collegeId': collegeId,
      });
      final data = res.data as Map<String, dynamic>;
      final assignments = data['assignments'] as List<dynamic>;
      return assignments
          .map((e) => TeacherAssignmentOption.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<String>> getTeacherBatchDivisions({
    required String collegeId,
  }) async {
    try {
      final res = await _dio.get('$_base/teacher/batch-divisions', queryParameters: {
        'collegeId': collegeId,
      });
      final data = res.data as Map<String, dynamic>;
      final list = data['batchDivisions'] as List<dynamic>;
      return list.cast<String>();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<LessonPlanListResponse> list({
    required String collegeId,
    required String role,
    String? search,
    String? academicYearId,
    String? termId,
    String? courseOfferingId,
    String? semesterId,
    String? subjectId,
    String? staffId,
    String? approvalStatus,
    String? executionStatus,
    String? startDate,
    String? endDate,
    int page = 1,
    int take = 20,
  }) async {
    try {
      final res = await _dio.get(_base, queryParameters: {
        'collegeId': collegeId,
        if (search != null && search.isNotEmpty) 'search': search,
        if (academicYearId != null && academicYearId.isNotEmpty)
          'academicYearId': academicYearId,
        if (termId != null && termId.isNotEmpty) 'termId': termId,
        if (courseOfferingId != null && courseOfferingId.isNotEmpty)
          'courseOfferingId': courseOfferingId,
        if (semesterId != null && semesterId.isNotEmpty) 'semesterId': semesterId,
        if (subjectId != null && subjectId.isNotEmpty) 'subjectId': subjectId,
        if (staffId != null && staffId.isNotEmpty) 'staffId': staffId,
        if (approvalStatus != null && approvalStatus.isNotEmpty)
          'approvalStatus': approvalStatus,
        if (executionStatus != null && executionStatus.isNotEmpty)
          'executionStatus': executionStatus,
        if (startDate != null && startDate.isNotEmpty) 'startDate': startDate,
        if (endDate != null && endDate.isNotEmpty) 'endDate': endDate,
        'page': page,
        'take': take,
        if (role == 'COLLEGE_FACULTY') 'myOwn': 'true',
      });
      return LessonPlanListResponse.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<LessonPlanModel> getOne({required String id}) async {
    try {
      final res = await _dio.get('$_base/$id');
      return LessonPlanModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<LessonPlanModel> create({
    required CreateLessonPlanPayload payload,
  }) async {
    try {
      final res = await _dio.post(_base, data: payload.toJson());
      return LessonPlanModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<LessonPlanModel> update({
    required String id,
    required UpdateLessonPlanPayload payload,
  }) async {
    try {
      final res = await _dio.patch('$_base/$id', data: payload.toJson());
      return LessonPlanModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> submit({required String id}) async {
    try {
      await _dio.post('$_base/$id/submit');
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> delete({required String id}) async {
    try {
      await _dio.delete('$_base/$id');
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Map<String, dynamic>> review({
    required String id,
    required ApproveLessonPlanPayload payload,
  }) async {
    try {
      final res = await _dio.post('$_base/$id/review', data: payload.toJson());
      return res.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<LessonPlanProgressModel> updateProgress({
    required String id,
    required LessonPlanProgressPayload payload,
  }) async {
    try {
      final res = await _dio.patch('$_base/$id/progress', data: payload.toJson());
      return LessonPlanProgressModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<LessonPlanAttachmentModel> uploadAttachment({
    required String lessonPlanId,
    required File file,
  }) async {
    try {
      final fileName = file.path.split('/').last;
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(file.path, filename: fileName),
      });
      final res = await _dio.post('$_base/$lessonPlanId/attachments', data: formData);
      return LessonPlanAttachmentModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> deleteAttachment({required String attachmentId}) async {
    try {
      await _dio.delete('$_base/attachments/$attachmentId');
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<LessonPlanStatsModel> dashboardStats() async {
    try {
      final res = await _dio.get('$_base/dashboard/stats');
      return LessonPlanStatsModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}
