import 'dart:typed_data';
import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import 'homework_models.dart';

class HomeworkRepository {
  Dio get _dio => DioClient.instance.client;

  Future<List<Homework>> list({
    String? overrideCollegeId,
    String? courseOfferingId,
    String? semesterId,
    String? subjectId,
    String? status,
    int page = 1,
    int take = 50,
  }) async {
    try {
      final res = await _dio.get('/homework', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
        if (courseOfferingId != null) 'courseOfferingId': courseOfferingId,
        if (semesterId != null) 'semesterId': semesterId,
        if (subjectId != null) 'subjectId': subjectId,
        if (status != null) 'status': status,
        'page': page,
        'take': take,
      });
      final data = res.data as Map<String, dynamic>;
      final raw = (data['data'] as List?) ?? [];
      return raw
          .map((e) => Homework.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Homework> getOne(String id, {String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/homework/$id', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return Homework.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Homework> create({
    required String courseOfferingId,
    required String semesterId,
    required String subjectId,
    required String title,
    required String description,
    required String dueDate,
    String? instructions,
    String? closeAt,
    bool allowLate = true,
    int latePenaltyPercent = 10,
    int maxResubmits = 1,
    String status = 'PUBLISHED',
    List<Uint8List> files = const [],
    String? overrideCollegeId,
  }) async {
    try {
      final form = FormData.fromMap({
        'courseOfferingId': courseOfferingId,
        'semesterId': semesterId,
        'subjectId': subjectId,
        'title': title,
        'description': description,
        'dueDate': dueDate,
        if (instructions != null) 'instructions': instructions,
        if (closeAt != null) 'closeAt': closeAt,
        'allowLate': allowLate.toString(),
        'latePenaltyPercent': latePenaltyPercent.toString(),
        'maxResubmits': maxResubmits.toString(),
        'status': status,
        'files': files
            .map((b) => MultipartFile.fromBytes(b,
                filename:
                    'hw-${DateTime.now().millisecondsSinceEpoch}-${files.indexOf(b)}.bin'))
            .toList(),
      });
      final res = await _dio.post('/homework', data: form, queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return Homework.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Homework> setStatus(
      String id, String action, String status,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.post('/homework/$id/$action', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return Homework.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Homework> publish(String id, {String? overrideCollegeId}) =>
      setStatus(id, 'publish', 'PUBLISHED', overrideCollegeId: overrideCollegeId);
  Future<Homework> close(String id, {String? overrideCollegeId}) =>
      setStatus(id, 'close', 'CLOSED', overrideCollegeId: overrideCollegeId);
  Future<Homework> archive(String id, {String? overrideCollegeId}) =>
      setStatus(id, 'archive', 'ARCHIVED', overrideCollegeId: overrideCollegeId);

  Future<void> remove(String id, {String? overrideCollegeId}) async {
    try {
      await _dio.delete('/homework/$id', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<HomeworkSubmission>> listSubmissions(String id,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/homework/$id/submissions', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      final body = res.data as Map<String, dynamic>;
      final raw = (body['data'] as List?) ?? [];
      return raw
          .map((e) =>
              HomeworkSubmission.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<HomeworkSubmission>> mySubmissions(String id,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/homework/$id/my-submissions',
          queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      final raw = (res.data as List?) ?? [];
      return raw
          .map((e) =>
              HomeworkSubmission.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<HomeworkSubmission> submit(
    String id, {
    String? content,
    List<Uint8List> files = const [],
    String? overrideCollegeId,
    void Function(int sent, int total)? onSendProgress,
  }) async {
    try {
      final form = FormData.fromMap({
        if (content != null) 'content': content,
        'files': files
            .map((b) => MultipartFile.fromBytes(b,
                filename:
                    'sub-${DateTime.now().millisecondsSinceEpoch}-${files.indexOf(b)}.bin'))
            .toList(),
      });
      final res = await _dio.post('/homework/$id/submissions', data: form,
          onSendProgress: onSendProgress,
          queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return HomeworkSubmission.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<HomeworkSubmission> grade(
    String id,
    String submissionId, {
    String? grade,
    String? feedback,
    String status = 'GRADED',
    String? overrideCollegeId,
  }) async {
    try {
      final res = await _dio.post(
          '/homework/$id/submissions/$submissionId/grade',
          data: {
            if (grade != null) 'grade': grade,
            if (feedback != null) 'feedback': feedback,
            'status': status,
          },
          queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return HomeworkSubmission.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<HomeworkStats> stats({String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/homework/stats', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return HomeworkStats.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<TeachingAssignmentItem>> myAssignments(
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/homework/my-assignments', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      final raw = (res.data as List?) ?? [];
      return raw
          .map((e) =>
              TeachingAssignmentItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}

final homeworkRepositoryProvider = HomeworkRepository();