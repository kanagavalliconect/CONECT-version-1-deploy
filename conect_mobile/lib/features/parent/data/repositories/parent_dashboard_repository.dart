
import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';
import '../models/parent_dashboard_model.dart';

class ParentDashboardRepository {
  final Dio _dio = DioClient.instance.client;

  Future<ParentDashboardModel> getDashboard({String? studentId}) async {
    try {
      final response = await _dio.get(
        '/campus/dashboard',
        queryParameters: {
          if (studentId != null && studentId.isNotEmpty) 'studentId': studentId,
        },
      );
      final outer = _asMap(response.data);
      final data = _asMap(outer['data']);

      if (data.isEmpty) {
        throw Exception('Dashboard data not found');
      }

      return ParentDashboardModel.fromJson(data);
    } on DioException catch (e) {
      throw Exception(_errorMessage(e, 'Unable to load parent dashboard'));
    }
  }

  Future<List<Map<String, dynamic>>> getChildren() async {
    try {
      final response = await _dio.get('/campus/parent/children');
      final data = _unwrap(response.data);

      if (data is! List) return [];

      return data
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } on DioException catch (e) {
      throw Exception(_errorMessage(e, 'Unable to load children'));
    }
  }

  Future<List<Map<String, dynamic>>> getHomework(String studentId) async {
    try {
      final response = await _dio.get(
        '/campus/parent/homework',
        queryParameters: {'studentId': studentId},
      );
      final data = _unwrap(response.data);

      if (data is! List) return [];

      return data
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } on DioException catch (e) {
      throw Exception(_errorMessage(e, 'Unable to load homework'));
    }
  }

  Future<Map<String, dynamic>> getReportCard(String studentId) async {
    try {
      final response = await _dio.get(
        '/campus/parent/report-card',
        queryParameters: {'studentId': studentId},
      );
      return _asMap(_unwrap(response.data));
    } on DioException catch (e) {
      throw Exception(_errorMessage(e, 'Unable to load report card'));
    }
  }

  Future<Map<String, dynamic>> getTimetable(
    String studentId, {
    int? dayOfWeek,
    bool weekly = false,
  }) async {
    try {
      final response = await _dio.get(
        weekly ? '/campus/parent/timetable/week' : '/campus/parent/timetable',
        queryParameters: {
          'studentId': studentId,
          if (!weekly && dayOfWeek != null) 'dayOfWeek': dayOfWeek,
        },
      );
      return _asMap(_unwrap(response.data));
    } on DioException catch (e) {
      throw Exception(_errorMessage(e, 'Unable to load timetable'));
    }
  }

  dynamic _unwrap(dynamic value) {
    if (value is Map && value.containsKey('data')) {
      return value['data'];
    }
    return value;
  }

  Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }
    return {};
  }

  String _errorMessage(DioException e, String fallback) {
    final data = e.response?.data;

    if (data is Map) {
      final message = data['message'];
      if (message is List) return message.join(', ');
      if (message != null) return message.toString();
    }

    return e.message ?? fallback;
  }
}
