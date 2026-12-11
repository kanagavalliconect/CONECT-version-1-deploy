
import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';
import '../models/exam_models.dart';

class ExamsRepository {
  Dio get _dio => DioClient.instance.client;

  // ==================================================
  // EXAM LIST
  // ==================================================

  Future<List<ExamModel>> list() async {
    try {
      final res = await _dio.get('/admin/exams');
      final raw = (res.data as List?) ?? [];

      return raw
          .map((e) => ExamModel.fromJson(
                Map<String, dynamic>.from(e as Map),
              ))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ==================================================
  // CREATE EXAM - SINGLE OR MULTIPLE CLASSES
  // ==================================================

  Future<String> create({
    required String name,
    required String category,
    String? classRoomId,
    List<String>? classRoomIds,
    required DateTime startDate,
    required DateTime endDate,
    required int maxMarks,
    required int passMarks,
    required List<Map<String, dynamic>> subjects,
  }) async {
    try {
      final selectedClassIds = classRoomIds ??
          (classRoomId != null ? [classRoomId] : <String>[]);

      if (selectedClassIds.isEmpty) {
        throw ArgumentError('Select at least one class');
      }

      final res = await _dio.post(
        '/admin/exams',
        data: {
          'name': name,
          'category': category,
          'classRoomIds': selectedClassIds,
          'classRoomId': selectedClassIds.first,
          'startDate': startDate.toIso8601String(),
          'endDate': endDate.toIso8601String(),
          'maxMarks': maxMarks,
          'passMarks': passMarks,
          'subjects': subjects,
        },
      );

      return (res.data as Map)['id']?.toString() ?? '';
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ==================================================
  // LIST CLASSES ASSIGNED TO AN EXAM
  // GET /admin/exams/:id/classes
  // ==================================================

  Future<Map<String, dynamic>> listClasses(String examId) async {
    try {
      final res = await _dio.get(
        '/admin/exams/$examId/classes',
      );

      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ==================================================
  // CLASS-SPECIFIC EXAM DETAIL
  // GET /admin/exams/:id/classes/:classRoomId
  // ==================================================

  Future<ExamDetailModel> classDetail({
    required String examId,
    required String classRoomId,
  }) async {
    try {
      final res = await _dio.get(
        '/admin/exams/$examId/classes/$classRoomId',
      );

      return ExamDetailModel.fromJson(
        Map<String, dynamic>.from(res.data as Map),
      );
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ==================================================
  // GENERAL EXAM DETAIL
  // Optional classRoomId supports selected class
  // ==================================================

  Future<ExamDetailModel> detail(
    String id, {
    String? classRoomId,
  }) async {
    try {
      final res = await _dio.get(
        '/admin/exams/$id',
        queryParameters: {
          if (classRoomId != null) 'classRoomId': classRoomId,
        },
      );

      return ExamDetailModel.fromJson(
        Map<String, dynamic>.from(res.data as Map),
      );
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ==================================================
  // CONFIGURE SUBJECTS FOR A CLASS
  // ==================================================

  Future<void> configureSubjects({
    required String examId,
    required String classRoomId,
    required List<Map<String, dynamic>> subjects,
  }) async {
    try {
      await _dio.post(
        '/admin/exams/$examId/subjects',
        data: {
          'classRoomId': classRoomId,
          'subjects': subjects,
        },
      );
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ==================================================
  // ASSIGN SUBJECT TEACHER
  // ==================================================

  Future<void> assignSubjectTeacher({
    required String examId,
    required String subjectId,
    required String? teacherId,
  }) async {
    try {
      await _dio.patch(
        '/admin/exams/$examId/subjects/$subjectId/teacher',
        data: {
          'teacherId': teacherId,
        },
      );
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ==================================================
  // ENTER MARKS - CLASS-SPECIFIC
  // ==================================================

  Future<void> enterMarks({
    required String examId,
    String? classRoomId,
    required List<Map<String, dynamic>> marks,
  }) async {
    try {
      await _dio.post(
        '/admin/exams/$examId/marks',
        data: {
          if (classRoomId != null) 'classRoomId': classRoomId,
          'marks': marks,
        },
      );
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ==================================================
  // VERIFY SUBJECT
  // ==================================================

  Future<void> verifySubject({
    required String examId,
    required String subjectId,
  }) async {
    try {
      await _dio.post(
        '/admin/exams/$examId/subjects/$subjectId/verify',
      );
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ==================================================
  // RETURN SUBJECT TO TEACHER
  // ==================================================

  Future<void> returnSubject({
    required String examId,
    required String subjectId,
    String? reason,
  }) async {
    try {
      await _dio.post(
        '/admin/exams/$examId/subjects/$subjectId/return',
        data: {
          'reason': reason,
        },
      );
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ==================================================
  // ADMIN REVIEW
  // Optional classRoomId
  // ==================================================

  Future<Map<String, dynamic>> adminExamReview(
    String examId, {
    String? classRoomId,
  }) async {
    try {
      final res = await _dio.get(
        '/admin/exams/$examId/review',
        queryParameters: {
          if (classRoomId != null) 'classRoomId': classRoomId,
        },
      );

      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ==================================================
  // LEGACY ADMIN REVIEW
  // ==================================================

  Future<Map<String, dynamic>> adminExamReviewLegacy(
    String examId,
  ) async {
    return adminExamReview(examId);
  }

  // ==================================================
  // LEGACY ADMIN VERIFY
  // ==================================================

  Future<void> adminVerifyExamSubject({
    required String examId,
    required String subjectId,
  }) async {
    await verifySubject(
      examId: examId,
      subjectId: subjectId,
    );
  }

  // ==================================================
  // LEGACY ADMIN RETURN
  // ==================================================

  Future<void> adminReturnExamSubject({
    required String examId,
    required String subjectId,
    required String reason,
  }) async {
    await returnSubject(
      examId: examId,
      subjectId: subjectId,
      reason: reason,
    );
  }

  // ==================================================
  // UPDATE EXAM
  // ==================================================

  Future<void> update(
    String id, {
    String? name,
    String? category,
    DateTime? startDate,
    DateTime? endDate,
    int? maxMarks,
    int? passMarks,
  }) async {
    try {
      await _dio.put(
        '/admin/exams/$id',
        data: {
          if (name != null) 'name': name,
          if (category != null) 'category': category,
          if (startDate != null)
            'startDate': startDate.toIso8601String(),
          if (endDate != null)
            'endDate': endDate.toIso8601String(),
          if (maxMarks != null) 'maxMarks': maxMarks,
          if (passMarks != null) 'passMarks': passMarks,
        },
      );
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ==================================================
  // PUBLISH SELECTED CLASS
  // POST /admin/exams/:id/classes/:classRoomId/publish
  // ==================================================

  Future<void> publishClass({
    required String examId,
    required String classRoomId,
  }) async {
    try {
      await _dio.post(
        '/admin/exams/$examId/classes/$classRoomId/publish',
      );
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ==================================================
  // UNPUBLISH SELECTED CLASS
  // ==================================================

  Future<void> unpublishClass({
    required String examId,
    required String classRoomId,
  }) async {
    try {
      await _dio.post(
        '/admin/exams/$examId/classes/$classRoomId/unpublish',
      );
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ==================================================
  // LEGACY PUBLISH
  // ==================================================

  Future<void> publish(String id) async {
    try {
      await _dio.post('/admin/exams/$id/publish');
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ==================================================
  // LEGACY UNPUBLISH
  // ==================================================

  Future<void> unpublish(String id) async {
    try {
      await _dio.post('/admin/exams/$id/unpublish');
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ==================================================
  // CLASS TEACHER REVIEW
  // ==================================================

  Future<Map<String, dynamic>> classTeacherReview(
    String examId,
  ) async {
    try {
      final res = await _dio.get(
        '/teacher/exams/$examId/review',
      );

      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ==================================================
  // CLASS TEACHER VERIFY
  // ==================================================

  Future<void> classTeacherVerifySubject({
    required String examId,
    required String subjectId,
  }) async {
    try {
      await _dio.post(
        '/teacher/exams/$examId/subjects/$subjectId/verify',
      );
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ==================================================
  // CLASS TEACHER RETURN
  // ==================================================

  Future<void> classTeacherReturnSubject({
    required String examId,
    required String subjectId,
    required String reason,
  }) async {
    try {
      await _dio.post(
        '/teacher/exams/$examId/subjects/$subjectId/return',
        data: {
          'reason': reason,
        },
      );
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ==================================================
  // ANALYTICS
  // Optional classRoomId
  // ==================================================

  Future<ExamAnalyticsModel> analytics(
    String id, {
    String? classRoomId,
  }) async {
    try {
      final res = await _dio.get(
        '/admin/exams/$id/analytics',
        queryParameters: {
          if (classRoomId != null) 'classRoomId': classRoomId,
        },
      );

      return ExamAnalyticsModel.fromJson(
        Map<String, dynamic>.from(res.data as Map),
      );
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

    // ==================================================
  // SUBMIT SUBJECT FOR VERIFICATION (DRAFT / RETURNED)
  // ==================================================

  Future<void> submitSubjectForVerification({
    required String examId,
    required String subjectId,
  }) async {
    try {
      await _dio.post(
        '/admin/exams/$examId/subjects/$subjectId/submit',
      );
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ==================================================
  // REPORT CARD
  // ==================================================

  Future<ReportCardModel> reportCard(
    String examId,
    String studentProfileId,
  ) async {
    try {
      final res = await _dio.get(
        '/admin/exams/$examId/report-card/$studentProfileId',
      );

      return ReportCardModel.fromJson(
        Map<String, dynamic>.from(res.data as Map),
      );
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}
