import 'package:dio/dio.dart';
import '../../../core/network/dio_client.dart';
import 'records_models.dart';

class RecordsRepository {
  Dio get _dio => DioClient.instance.client;

  Map<String, dynamic> _q({String? overrideCollegeId}) => {
        if (overrideCollegeId != null && overrideCollegeId.isNotEmpty)
          'overrideCollegeId': overrideCollegeId,
      };

  // ── Fee heads & scholarships ───────────────────────────────────────────
  Future<({List<FeeHead> heads, List<Scholarship> scholarships})>
      feeHeads({String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/fee-heads',
          queryParameters: _q(overrideCollegeId: overrideCollegeId));
      final data = res.data as Map<String, dynamic>;
      final heads = ((data['feeHeads'] as List?) ?? [])
          .map((e) => FeeHead.fromJson(e as Map<String, dynamic>))
          .toList();
      final sch = ((data['scholarships'] as List?) ?? [])
          .map((e) => Scholarship.fromJson(e as Map<String, dynamic>))
          .toList();
      return (heads: heads, scholarships: sch);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<FeeHead> createHead(Map<String, dynamic> body,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.post('/fee-heads/heads', data: body,
          queryParameters: _q(overrideCollegeId: overrideCollegeId));
      return FeeHead.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<FeeHead> updateHead(String id, Map<String, dynamic> body,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.patch('/fee-heads/heads/$id', data: body,
          queryParameters: _q(overrideCollegeId: overrideCollegeId));
      return FeeHead.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> deleteHead(String id, {String? overrideCollegeId}) async {
    try {
      await _dio.delete('/fee-heads/heads/$id',
          queryParameters: _q(overrideCollegeId: overrideCollegeId));
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Scholarship> createScholarship(Map<String, dynamic> body,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.post('/fee-heads/scholarships', data: body,
          queryParameters: _q(overrideCollegeId: overrideCollegeId));
      return Scholarship.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ── Installments & refunds ─────────────────────────────────────────────
  Future<List<FeeInstallment>> installments(String studentFeeId,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/fee-heads/installments/$studentFeeId',
          queryParameters: _q(overrideCollegeId: overrideCollegeId));
      final raw = (res.data as List?) ?? [];
      return raw
          .map((e) => FeeInstallment.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<FeeInstallment> createInstallment(Map<String, dynamic> body,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.post('/fee-heads/installments', data: body,
          queryParameters: _q(overrideCollegeId: overrideCollegeId));
      return FeeInstallment.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<FeeRefund>> refunds(String studentFeeId,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/fee-heads/refunds/$studentFeeId',
          queryParameters: _q(overrideCollegeId: overrideCollegeId));
      final raw = (res.data as List?) ?? [];
      return raw
          .map((e) => FeeRefund.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<FeeRefund> createRefund(Map<String, dynamic> body,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.post('/fee-heads/refunds', data: body,
          queryParameters: _q(overrideCollegeId: overrideCollegeId));
      return FeeRefund.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ── Results (SGPA / CGPA) + transcript ─────────────────────────────────
  Future<List<ResultSummary>> results(String studentId,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/exams/results/$studentId',
          queryParameters: _q(overrideCollegeId: overrideCollegeId));
      final raw = (res.data as List?) ?? [];
      return raw
          .map((e) => ResultSummary.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<ResultSummary> upsertResult(Map<String, dynamic> body,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.post('/exams/results', data: body,
          queryParameters: _q(overrideCollegeId: overrideCollegeId));
      return ResultSummary.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Transcript> transcript(String studentId,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/exams/transcript/$studentId',
          queryParameters: _q(overrideCollegeId: overrideCollegeId));
      return Transcript.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ── Clinical ───────────────────────────────────────────────────────────
  Future<List<ClinicalRotation>> rotations(
      {String? studentId, String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/clinical/rotations', queryParameters: {
        ..._q(overrideCollegeId: overrideCollegeId),
        if (studentId != null && studentId.isNotEmpty) 'studentId': studentId,
      });
      final raw = (res.data as List?) ?? [];
      return raw
          .map((e) => ClinicalRotation.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<ClinicalRotation> createRotation(Map<String, dynamic> body,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.post('/clinical/rotations', data: body,
          queryParameters: _q(overrideCollegeId: overrideCollegeId));
      return ClinicalRotation.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> deleteRotation(String id, {String? overrideCollegeId}) async {
    try {
      await _dio.delete('/clinical/rotations/$id',
          queryParameters: _q(overrideCollegeId: overrideCollegeId));
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<LogbookEntry>> logbook(String rotationId,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/clinical/logbook/$rotationId',
          queryParameters: _q(overrideCollegeId: overrideCollegeId));
      final raw = (res.data as List?) ?? [];
      return raw
          .map((e) => LogbookEntry.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<LogbookEntry> createLogbook(Map<String, dynamic> body,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.post('/clinical/logbook', data: body,
          queryParameters: _q(overrideCollegeId: overrideCollegeId));
      return LogbookEntry.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<ClinicalAssessment>> assessments(
      {String? studentId, String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/clinical/assessments', queryParameters: {
        ..._q(overrideCollegeId: overrideCollegeId),
        if (studentId != null && studentId.isNotEmpty) 'studentId': studentId,
      });
      final raw = (res.data as List?) ?? [];
      return raw
          .map((e) => ClinicalAssessment.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<ClinicalAssessment> createAssessment(Map<String, dynamic> body,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.post('/clinical/assessments', data: body,
          queryParameters: _q(overrideCollegeId: overrideCollegeId));
      return ClinicalAssessment.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}

final recordsRepositoryProvider = RecordsRepository();