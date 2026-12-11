
import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';
import '../data/models/exam_models.dart';

class ExamsRepository {
  Dio get _dio => DioClient.instance.client;

  // --------------------------------------------------
  // LIST EXAMS
  // --------------------------------------------------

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

  // --------------------------------------------------
  // CREATE EXAM - MULTIPLE CLASSES
  // --------------------------------------------------

  Future<String> create({
    required String name,
    required String category,
    required List<String> classRoomIds,
    required DateTime startDate,
    required DateTime endDate,
    required int maxMarks,
    required int passMarks,
    List<Map<String, dynamic>>? subjects,
  }) async {
    try {
      if (classRoomIds.isEmpty) {
        throw Exception('Select at least one class');
      }

      final res = await _dio.post(
        '/admin/exams',
        data: {
          'name': name,
          'category': category,
          'classRoomIds': classRoomIds,
          'startDate': startDate.toIso8601String(),
          'endDate': endDate.toIso8601String(),
          'maxMarks': maxMarks,
          'passMarks': passMarks,
          if (subjects != null) 'subjects': subjects,
        },
      );

      return (res.data as Map)['id']?.toString() ?? '';
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // Legacy single-class create support.
  Future<String> createSingleClass({
    required String name,
    required String category,
    required String classRoomId,
    required DateTime startDate,
    required DateTime endDate,
    required int maxMarks,
    required int passMarks,
  }) {
    return create(
      name: name,
      category: category,
      classRoomIds: [classRoomId],
      startDate: startDate,
      endDate: endDate,
      maxMarks: maxMarks,
      passMarks: passMarks,
    );
  }

  // --------------------------------------------------
  // LIST CLASSES ASSOCIATED WITH AN EXAM
  // --------------------------------------------------

  Future<Map<String, dynamic>> listClasses(String examId) async {
    try {
      final res = await _dio.get('/admin/exams/$examId/classes');

      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // --------------------------------------------------
  // CLASS-WISE EXAM DETAIL
  // --------------------------------------------------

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

  // Legacy detail support.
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

  // --------------------------------------------------
  // UPDATE EXAM
  // --------------------------------------------------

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

  // --------------------------------------------------
  // CONFIGURE SUBJECTS FOR A CLASS
  // --------------------------------------------------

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

  // --------------------------------------------------
  // ASSIGN SUBJECT TEACHER
  // --------------------------------------------------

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

  // --------------------------------------------------
  // ENTER MARKS FOR A SELECTED CLASS
  // --------------------------------------------------

  Future<void> enterMarks({
    required String examId,
    required String classRoomId,
    required List<Map<String, dynamic>> marks,
  }) async {
    try {
      await _dio.post(
        '/admin/exams/$examId/marks',
        data: {
          'classRoomId': classRoomId,
          'marks': marks,
        },
      );
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // --------------------------------------------------
  // PUBLISH SELECTED CLASS
  // --------------------------------------------------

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

  // --------------------------------------------------
  // UNPUBLISH SELECTED CLASS
  // --------------------------------------------------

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

  // Legacy primary-class methods.
  Future<void> publish(String id) async {
    try {
      await _dio.post('/admin/exams/$id/publish');
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> unpublish(String id) async {
    try {
      await _dio.post('/admin/exams/$id/unpublish');
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // --------------------------------------------------
  // ADMIN CLASS REVIEW
  // --------------------------------------------------

  Future<Map<String, dynamic>> adminExamReview({
    required String examId,
    required String classRoomId,
  }) async {
    try {
      final res = await _dio.get(
        '/admin/exams/$examId/review',
        queryParameters: {
          'classRoomId': classRoomId,
        },
      );

      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // --------------------------------------------------
  // VERIFY SUBJECT
  // --------------------------------------------------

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

  // --------------------------------------------------
  // RETURN SUBJECT TO TEACHER
  // --------------------------------------------------

  Future<void> returnSubject({
    required String examId,
    required String subjectId,
    required String reason,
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

  // --------------------------------------------------
  // CLASS-WISE ANALYTICS
  // --------------------------------------------------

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

  // --------------------------------------------------
  // STUDENT REPORT CARD
  // --------------------------------------------------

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

  // --------------------------------------------------
  // CLASS TEACHER REVIEW
  // --------------------------------------------------

  Future<Map<String, dynamic>> classTeacherReview(
    String examId, {
    String? classRoomId,
  }) async {
    try {
      final res = await _dio.get(
        '/teacher/exams/$examId/review',
        queryParameters: {
          if (classRoomId != null) 'classRoomId': classRoomId,
        },
      );

      final data = res.data;

      if (data is Map && data['data'] is Map) {
        return Map<String, dynamic>.from(data['data'] as Map);
      }

      return Map<String, dynamic>.from(data as Map);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // --------------------------------------------------
  // CLASS TEACHER VERIFY SUBJECT
  // --------------------------------------------------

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

    // --------------------------------------------------
  // SUBMIT SUBJECT FOR VERIFICATION (DRAFT / RETURNED)
  // --------------------------------------------------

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

  // --------------------------------------------------
  // CLASS TEACHER RETURN SUBJECT
  // --------------------------------------------------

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
}
