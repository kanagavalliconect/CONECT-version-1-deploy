import 'dart:typed_data';
import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import 'discipline_models.dart';

class DisciplineRepository {
  Dio get _dio => DioClient.instance.client;

  Future<List<DisciplineCase>> list({
    String? overrideCollegeId,
    String? status,
    String? severity,
    String? departmentId,
    int page = 1,
    int take = 50,
  }) async {
    try {
      final res = await _dio.get('/discipline/cases', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
        if (status != null) 'status': status,
        if (severity != null) 'severity': severity,
        if (departmentId != null) 'departmentId': departmentId,
        'page': page,
        'take': take,
      });
      final data = res.data as Map<String, dynamic>;
      final raw = (data['data'] as List?) ?? [];
      return raw
          .map((e) => DisciplineCase.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<DisciplineCase> getOne(String id, {String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/discipline/cases/$id', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return DisciplineCase.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<DisciplineCase> create({
    required String studentId,
    required String title,
    required String description,
    required String place,
    required String incidentDate,
    String? category,
    String? severity,
    List<Uint8List> photos = const [],
    String? overrideCollegeId,
  }) async {
    try {
      final form = FormData.fromMap({
        'studentId': studentId,
        'title': title,
        'description': description,
        'place': place,
        'incidentDate': incidentDate,
        if (category != null) 'category': category,
        if (severity != null) 'severity': severity,
        'photos': photos
            .map((b) => MultipartFile.fromBytes(b,
                filename:
                    'case-${DateTime.now().millisecondsSinceEpoch}-${photos.indexOf(b)}.jpg'))
            .toList(),
      });
      final res = await _dio.post('/discipline/cases',
          data: form, queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return DisciplineCase.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<DisciplineCase> review(
      String id, String decision, String? remarks,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.post('/discipline/cases/$id/review',
          data: { 'decision': decision, if (remarks != null) 'remarks': remarks },
          queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return DisciplineCase.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<DisciplineCase> addAction(
      String id, Map<String, dynamic> body,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.post('/discipline/cases/$id/action', data: body,
          queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return DisciplineCase.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<DisciplineCase> close(String id, {String? overrideCollegeId}) async {
    try {
      final res = await _dio.post('/discipline/cases/$id/close', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return DisciplineCase.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<DisciplineCase> appeal(String id, String reason,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.post('/discipline/cases/$id/appeal',
          data: { 'reason': reason }, queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return DisciplineCase.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<DisciplineCase> decideAppeal(
      String appealId, String decision,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.post('/discipline/appeals/$appealId/decision',
          data: { 'decision': decision }, queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return DisciplineCase.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<DisciplineReply> reply(
      String id, String message,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.post('/discipline/cases/$id/reply',
          data: { 'message': message }, queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return DisciplineReply.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Map<String, dynamic>> deleteCase(
      String id, {String? overrideCollegeId}) async {
    try {
      final res = await _dio.delete('/discipline/cases/$id', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return res.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<DisciplineStats> stats({String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/discipline/cases/stats', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return DisciplineStats.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<DisciplineAnalyticsStats> analytics({String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/discipline/cases/analytics', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return DisciplineAnalyticsStats.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}

final disciplineRepositoryProvider = DisciplineRepository();