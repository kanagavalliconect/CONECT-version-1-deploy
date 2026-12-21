import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import '../../../core/network/dio_client.dart';

class LessonPlanRepository {
  LessonPlanRepository([Dio? dio]) : _dio = dio ?? DioClient.instance.client;
  final Dio _dio;

  Future<Map<String, dynamic>> _object(Response<dynamic> response) async {
    final data = response.data;
    return Map<String, dynamic>.from(
        data is Map && data['data'] is Map ? data['data'] as Map : data as Map);
  }

  Future<List<Map<String, dynamic>>> _list(Response<dynamic> response) async {
    final data = response.data;
    final value = data is Map ? (data['data'] ?? data) : data;
    if (value is! List) return const [];
    return value.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  Future<Map<String, dynamic>> loadPlans({
    String? search,
    String? status,
    String? academicYear,
    String? classRoomId,
    String? subjectId,
    String? teacherId,
    String? term,
    String? section,
    String? fromDate,
    String? toDate,
    String? childId,
    int page = 1,
  }) async {
    final response = await _dio.get('/lesson-plans', queryParameters: {
      if (search?.trim().isNotEmpty == true) 'search': search!.trim(),
      if (status?.isNotEmpty == true) 'status': status,
      if (academicYear?.isNotEmpty == true) 'academicYear': academicYear,
      if (classRoomId?.isNotEmpty == true) 'classRoomId': classRoomId,
      if (subjectId?.isNotEmpty == true) 'subjectId': subjectId,
      if (teacherId?.isNotEmpty == true) 'teacherId': teacherId,
      if (term?.isNotEmpty == true) 'term': term,
      if (section?.isNotEmpty == true) 'section': section,
      if (fromDate != null) 'fromDate': fromDate,
      if (toDate != null) 'toDate': toDate,
      if (childId != null) 'childId': childId,
      'page': page,
      'limit': 50,
    });
    final data = response.data;
    if (data is Map && data['data'] is List) {
      return {
        'items': (data['data'] as List)
            .map((item) => Map<String, dynamic>.from(item as Map))
            .toList(),
        'meta': data['meta'] ?? {}
      };
    }
    return {'items': await _list(response), 'meta': {}};
  }

  Future<Map<String, dynamic>> summary({String? childId}) async =>
      _object(await _dio.get('/lesson-plans/summary',
          queryParameters: {if (childId != null) 'childId': childId}));
  Future<Map<String, dynamic>> options() async =>
      _object(await _dio.get('/lesson-plans/options'));
  Future<List<Map<String, dynamic>>> terms() async =>
      _list(await _dio.get('/lesson-plans/terms'));
  Future<Map<String, dynamic>> saveTerm(Map<String, dynamic> term,
          {String? id}) async =>
      _object(id == null
          ? await _dio.post('/lesson-plans/terms', data: term)
          : await _dio.patch('/lesson-plans/terms/$id', data: term));
  Future<List<Map<String, dynamic>>> templates() async =>
      _list(await _dio.get('/lesson-plans/templates'));
  Future<Map<String, dynamic>> createTemplate(
          Map<String, dynamic> template) async =>
      _object(await _dio.post('/lesson-plans/templates', data: template));
  Future<Map<String, dynamic>> reports([Map<String, dynamic>? filters]) async =>
      _object(
          await _dio.get('/lesson-plans/reports', queryParameters: filters));
  Future<List<int>> exportReport(String format,
      [Map<String, dynamic>? filters]) async {
    final response = await _dio.get<List<int>>('/lesson-plans/reports/export',
        queryParameters: {'format': format, ...?filters},
        options: Options(responseType: ResponseType.bytes));
    return response.data ?? const [];
  }

  Future<Map<String, dynamic>> save(Map<String, dynamic> payload,
          {String? id}) async =>
      _object(
        id == null
            ? await _dio.post('/lesson-plans', data: payload)
            : await _dio.patch('/lesson-plans/$id', data: payload),
      );
  Future<void> submit(String id) async {
    await _dio.post('/lesson-plans/$id/submit');
  }

  Future<void> review(String id, String decision, {String? remarks}) async {
    await _dio.post('/lesson-plans/$id/review',
        data: {'decision': decision, if (remarks != null) 'remarks': remarks});
  }

  Future<void> progress(String id, String status,
      {String? notes,
      String? studentUnderstanding,
      String? learningDifficulties}) async {
    await _dio.post('/lesson-plans/$id/progress', data: {
      'status': status,
      if (notes != null) 'teachingNotes': notes,
      if (studentUnderstanding != null)
        'studentUnderstanding': studentUnderstanding,
      if (learningDifficulties != null)
        'learningDifficulties': learningDifficulties
    });
  }

  Future<void> createHomework(
      String lessonPlanId, Map<String, dynamic> payload) async {
    await _dio.post('/lesson-plans/$lessonPlanId/homework', data: payload);
  }

  Future<List<Map<String, dynamic>>> history(String id) async =>
      _list(await _dio.get('/lesson-plans/$id/history'));

  Future<String> uploadFile(PlatformFile file) async {
    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) {
      throw const FormatException('Could not read the selected file.');
    }
    final response = await _dio.post('/lesson-plans/upload',
        data: FormData.fromMap({
          'file': MultipartFile.fromBytes(bytes, filename: file.name),
        }));
    final result = _unwrapMap(response.data);
    final url = result['publicUrl']?.toString();
    if (url == null || url.isEmpty) {
      throw const FormatException('Upload did not return a resource URL.');
    }
    return url;
  }

  Map<String, dynamic> _unwrapMap(dynamic data) {
    if (data is Map && data['data'] is Map) {
      return Map<String, dynamic>.from(data['data'] as Map);
    }
    if (data is Map) return Map<String, dynamic>.from(data);
    throw const FormatException('Invalid upload response.');
  }
}
