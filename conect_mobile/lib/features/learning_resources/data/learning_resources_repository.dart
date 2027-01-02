import 'package:dio/dio.dart';
import '../../../core/network/dio_client.dart';

class LearningResourcesRepository {
  LearningResourcesRepository([Dio? dio]) : _dio = dio ?? DioClient.instance.client;
  final Dio _dio;
  dynamic _data(Response<dynamic> r) => r.data is Map && r.data['data'] != null ? r.data['data'] : r.data;
  Future<Map<String, dynamic>> summary({String? childId}) async => Map<String, dynamic>.from(_data(await _dio.get('/learning-resources/summary', queryParameters: {if (childId != null) 'childId': childId})) as Map);
  Future<List<Map<String, dynamic>>> questions({String search = '', String? subjectId, String? difficulty, String? status, String? childId}) async {
    final data = _data(await _dio.get('/learning-resources/questions', queryParameters: {if (search.isNotEmpty) 'search': search, if (subjectId != null) 'subjectId': subjectId, if (difficulty != null) 'difficulty': difficulty, if (status != null) 'status': status, if (childId != null) 'childId': childId}));
    final rows = data is Map ? data['items'] : data;
    return rows is List ? rows.map((e) => Map<String, dynamic>.from(e as Map)).toList() : [];
  }
  Future<List<Map<String, dynamic>>> resources({String search = '', String? subjectId, String? childId}) async {
    final data = _data(await _dio.get('/learning-resources/resources', queryParameters: {if (search.isNotEmpty) 'search': search, if (subjectId != null) 'subjectId': subjectId, if (childId != null) 'childId': childId}));
    final rows = data is Map ? data['items'] : data;
    return rows is List ? rows.map((e) => Map<String, dynamic>.from(e as Map)).toList() : [];
  }
  Future<List<Map<String, dynamic>>> options({String? childId}) async {
    final data = _data(await _dio.get('/learning-resources/options', queryParameters: {if (childId != null) 'childId': childId}));
    return data is List ? data.map((e) => Map<String, dynamic>.from(e as Map)).toList() : [];
  }
  Future<List<Map<String, dynamic>>> children() async {
    final data = _data(await _dio.get('/learning-resources/children'));
    return data is List ? data.map((e) => Map<String, dynamic>.from((e as Map)['child'] as Map)).toList() : [];
  }
  Future<void> bookmark(String id) async { await _dio.post('/learning-resources/questions/$id/bookmark'); }
  Future<Map<String, dynamic>> review(String id, String decision) async => Map<String, dynamic>.from(_data(await _dio.post('/learning-resources/questions/$id/review', data: {'decision': decision})) as Map);
  Future<void> setPublished(String id, bool publish) async { await _dio.patch('/learning-resources/questions/$id/publish', data: {'publish': publish}); }
  Future<Map<String, dynamic>> view(String id, {bool download = false, String? childId}) async => Map<String, dynamic>.from(_data(await _dio.post('/learning-resources/resources/$id/${download ? 'download' : 'view'}', queryParameters: {if (childId != null) 'childId': childId})) as Map);
  Future<Map<String, dynamic>> practice(Map<String, String> answers) async => Map<String, dynamic>.from(_data(await _dio.post('/learning-resources/practice', data: {'answers': answers})) as Map);
  Future<void> createQuestion(Map<String, dynamic> data) async { await _dio.post('/learning-resources/questions', data: data); }
  Future<String> upload(String path, String name) async {
    final r = await _dio.post('/learning-resources/upload', data: FormData.fromMap({'file': await MultipartFile.fromFile(path, filename: name)}));
    return _data(r)['fileUrl'] as String;
  }
  Future<void> createResource(Map<String, dynamic> data) async { await _dio.post('/learning-resources/resources', data: data); }
  Future<void> setResourcePublished(String id, bool publish) async { await _dio.patch('/learning-resources/resources/$id/publish', data: {'publish': publish}); }
}
