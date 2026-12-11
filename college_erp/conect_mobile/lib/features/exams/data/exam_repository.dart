import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import 'exam_models.dart';

class ExamRepository {
  Dio get _dio => DioClient.instance.client;

  // ── Events ───────────────────────────────────────────────────────────
  Future<List<Exam>> list({
    String? overrideCollegeId,
    String? courseOfferingId,
    String? semesterId,
    String? status,
    int page = 1,
    int take = 50,
  }) async {
    try {
      final res = await _dio.get('/exams', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
        if (courseOfferingId != null) 'courseOfferingId': courseOfferingId,
        if (semesterId != null) 'semesterId': semesterId,
        if (status != null) 'status': status,
        'page': page,
        'take': take,
      });
      final data = res.data as Map<String, dynamic>;
      final raw = (data['data'] as List?) ?? [];
      return raw
          .map((e) => Exam.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Exam> getOne(String id, {String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/exams/$id', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return Exam.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Exam> create(Map<String, dynamic> body, {String? overrideCollegeId}) async {
    try {
      final res = await _dio.post('/exams', data: body, queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return Exam.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Exam> update(String id, Map<String, dynamic> body,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.patch('/exams/$id', data: body, queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return Exam.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> remove(String id, {String? overrideCollegeId}) async {
    try {
      await _dio.delete('/exams/$id', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ── Event status ─────────────────────────────────────────────────────
  Future<Exam> publish(String id, {String? overrideCollegeId}) async {
    try {
      final res = await _dio.post('/exams/$id/publish', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return Exam.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Exam> close(String id, {String? overrideCollegeId}) async {
    try {
      final res = await _dio.post('/exams/$id/close', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return Exam.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ── Papers (per subject) ─────────────────────────────────────────────
  Future<ExamPaper> addPaper(String examId, Map<String, dynamic> body,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.post('/exams/$examId/papers', data: body,
          queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return ExamPaper.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<ExamPaper> updatePaper(
      String examId, String paperId, Map<String, dynamic> body,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.patch('/exams/$examId/papers/$paperId',
          data: body, queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return ExamPaper.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> removePaper(String examId, String paperId,
      {String? overrideCollegeId}) async {
    try {
      await _dio.delete('/exams/$examId/papers/$paperId', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ── Marks ────────────────────────────────────────────────────────────
  Future<List<RosterEntry>> roster(String examId,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/exams/$examId/roster', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      final raw = (res.data as List?) ?? [];
      return raw
          .map((e) => RosterEntry.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Map<String, dynamic>> saveMarks(
      String examId, String paperId, List<Map<String, dynamic>> marks,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.post('/exams/$examId/papers/$paperId/marks',
          data: {'marks': marks}, queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return res.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ── Results / grade scales ───────────────────────────────────────────
  Future<Exam> publishResults(String id, {String? overrideCollegeId}) async {
    try {
      final res = await _dio.post('/exams/$id/publish-results', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return Exam.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Exam> reopenResults(String id, {String? overrideCollegeId}) async {
    try {
      final res = await _dio.post('/exams/$id/reopen-results', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return Exam.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<ExamResultRow>> results({
    String? overrideCollegeId,
    String? courseOfferingId,
    String? semesterId,
  }) async {
    try {
      final res = await _dio.get('/exams/results', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
        if (courseOfferingId != null) 'courseOfferingId': courseOfferingId,
        if (semesterId != null) 'semesterId': semesterId,
      });
      final raw = (res.data as List?) ?? [];
      return raw
          .map((e) => ExamResultRow.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<GradeScale>> gradeScales({String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/exams/grade-scales', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      final raw = (res.data as List?) ?? [];
      return raw
          .map((e) => GradeScale.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ── Student self-service ──
  Future<List<StudentExam>> myExams() async {
    try {
      final res = await _dio.get('/me/exams');
      final raw = (res.data as List?) ?? [];
      return raw
          .map((e) => StudentExam.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<StudentResult>> myResults() async {
    try {
      final res = await _dio.get('/me/results');
      final raw = (res.data as List?) ?? [];
      return raw
          .map((e) => StudentResult.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}

final examRepositoryProvider = ExamRepository();