import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import '../../../core/network/dio_client.dart';

class PreviousYearPapersRepository {
  PreviousYearPapersRepository([Dio? dio]) : _dio = dio ?? DioClient.instance.client;
  final Dio _dio;

  dynamic _data(Response<dynamic> response) => response.data is Map && response.data['data'] != null ? response.data['data'] : response.data;

  Future<Map<String, dynamic>> options({String? childId}) async =>
      Map<String, dynamic>.from(_data(await _dio.get('/previous-year-question-papers/options', queryParameters: {if (childId != null) 'childId': childId})) as Map);

  Future<Map<String, dynamic>> dashboard({String? childId}) async =>
      Map<String, dynamic>.from(_data(await _dio.get('/previous-year-question-papers/dashboard', queryParameters: {if (childId != null) 'childId': childId})) as Map);

  Future<List<Map<String, dynamic>>> papers({String? childId, String? classRoomId, String? subjectId, String? academicYear, String? examYear, String? examType, String search = ''}) async {
    final data = _data(await _dio.get('/previous-year-question-papers', queryParameters: {
      if (childId != null) 'childId': childId,
      if (classRoomId != null) 'classRoomId': classRoomId,
      if (subjectId != null) 'subjectId': subjectId,
      if (academicYear != null) 'academicYear': academicYear,
      if (examYear != null) 'examYear': examYear,
      if (examType != null) 'examType': examType,
      if (search.trim().isNotEmpty) 'search': search.trim(),
    }));
    return (data as List? ?? []).map((row) => Map<String, dynamic>.from(row as Map)).toList();
  }

  Future<void> upload({required List<PlatformFile> files, required Map<String, dynamic> metadata, required void Function(int sent, int total) onProgress}) async {
    final parts = <MultipartFile>[];
    for (final file in files) {
      if (file.path == null) throw Exception('The selected file could not be read.');
      parts.add(await MultipartFile.fromFile(file.path!, filename: file.name));
    }
    await _dio.post('/previous-year-question-papers/upload',
      data: FormData.fromMap({...metadata, 'files': parts}),
      onSendProgress: onProgress,
    );
  }

  Future<void> update(String id, Map<String, dynamic> data) async {
    await _dio.patch('/previous-year-question-papers/$id', data: data);
  }

  Future<void> replace(String id, PlatformFile file) async {
    if (file.path == null) throw Exception('The selected file could not be read.');
    await _dio.post('/previous-year-question-papers/$id/replace', data: FormData.fromMap({'file': await MultipartFile.fromFile(file.path!, filename: file.name)}));
  }

  Future<void> publish(String id, bool value) async {
    await _dio.patch('/previous-year-question-papers/$id/publish', data: {'publish': value});
  }

  Future<void> remove(String id) async {
    await _dio.delete('/previous-year-question-papers/$id');
  }

  Future<String> fileUrl(String id, {String? childId}) async {
    final data = _data(await _dio.get('/previous-year-question-papers/$id/file', queryParameters: {if (childId != null) 'childId': childId}));
    return (data as Map)['url'] as String;
  }
}
