import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';

class TeacherExamRepository {
  final Dio _dio = DioClient.instance.client;

  List<dynamic> _extractList(dynamic responseData) {
    if (responseData is List) return responseData;

    if (responseData is Map) {
      final data = responseData['data'];

      if (data is List) return data;
      if (data is Map && data['data'] is List) {
        return data['data'] as List;
      }
    }

    return [];
  }

  Map<String, dynamic> _extractObject(dynamic responseData) {
    if (responseData is Map) {
      final data = responseData['data'];

      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }

      return Map<String, dynamic>.from(responseData);
    }

    throw const FormatException('Invalid exam response format');
  }

  Future<List<Map<String, dynamic>>> getExams() async {
    final response = await _dio.get('/teacher/exams');

    return _extractList(response.data)
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  Future<Map<String, dynamic>> getExamDetail(String examId) async {
    final response = await _dio.get('/teacher/exams/$examId');
    return _extractObject(response.data);
  }

  Future<void> submitSubject({
  required String examId,
  required String subjectId,
}) async {
  await _dio.post(
    '/teacher/exams/$examId/subjects/$subjectId/submit',
  );
}

  Future<void> saveMarks({
    required String examId,
    required List<Map<String, dynamic>> marks,
  }) async {
    await _dio.post(
      '/teacher/exams/$examId/marks',
      data: {'marks': marks},
    );
  }
}
