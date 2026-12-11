import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../models/exam_models.dart';

class ExamsRepository {
  Dio get _dio => DioClient.instance.client;

  Future<List<ExamModel>> list() async {
    try {
      final res = await _dio.get('/admin/exams');
      final raw = (res.data as List?) ?? [];
      return raw
          .map((e) => ExamModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<String> create({
    required String name,
    required String category,
    required String classRoomId,
    required DateTime startDate,
    required DateTime endDate,
    required int maxMarks,
    required int passMarks,
  }) async {
    try {
      final res = await _dio.post('/admin/exams', data: {
        'name': name,
        'category': category,
        'classRoomId': classRoomId,
        'startDate': startDate.toIso8601String(),
        'endDate': endDate.toIso8601String(),
        'maxMarks': maxMarks,
        'passMarks': passMarks,
      });
      return (res.data as Map)['id']?.toString() ?? '';
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<ExamDetailModel> detail(String id) async {
    try {
      final res = await _dio.get('/admin/exams/$id');
      return ExamDetailModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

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
      await _dio.put('/admin/exams/$id', data: {
        if (name != null) 'name': name,
        if (category != null) 'category': category,
        if (startDate != null) 'startDate': startDate.toIso8601String(),
        if (endDate != null) 'endDate': endDate.toIso8601String(),
        if (maxMarks != null) 'maxMarks': maxMarks,
        if (passMarks != null) 'passMarks': passMarks,
      });
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> enterMarks({
    required String examId,
    required List<Map<String, dynamic>> marks,
  }) async {
    try {
      await _dio.post('/admin/exams/$examId/marks', data: {'marks': marks});
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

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

  Future<ExamAnalyticsModel> analytics(String id) async {
    try {
      final res = await _dio.get('/admin/exams/$id/analytics');
      return ExamAnalyticsModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<ReportCardModel> reportCard(
      String examId, String studentProfileId) async {
    try {
      final res =
          await _dio.get('/admin/exams/$examId/report-card/$studentProfileId');
      return ReportCardModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}
