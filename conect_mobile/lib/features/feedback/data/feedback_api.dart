import 'package:dio/dio.dart';
import 'package:flutter/material.dart' show DateTimeRange;
import '../../../core/network/dio_client.dart';

class FeedbackApi {
  FeedbackApi._();
  static final FeedbackApi instance = FeedbackApi._();
  Dio get _dio => DioClient.instance.client;

  Future<Map<String, dynamic>> stats() async => Map<String, dynamic>.from(
      (await _dio.get('/feedback/stats')).data as Map);

  Future<List<Map<String, dynamic>>> analytics({DateTimeRange? dates}) async =>
      ((await _dio.get('/feedback/analytics', queryParameters: {
        if (dates != null) 'from': dates.start.toIso8601String(),
        if (dates != null) 'to': dates.end.toIso8601String(),
      }))
              .data as List)
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

  Future<List<Map<String, dynamic>>> staff() async =>
      ((await _dio.get('/feedback/staff')).data as List)
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

  Future<List<Map<String, dynamic>>> children() async =>
      ((await _dio.get('/feedback/children')).data as List)
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

  Future<List<Map<String, dynamic>>> recipients(String role) async =>
      ((await _dio.get('/feedback/recipients', queryParameters: {'role': role}))
              .data as List)
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

  Future<Map<String, dynamic>> list({
    String? status,
    String? search,
    String? category,
    String? role,
    DateTimeRange? dates,
    int offset = 0,
  }) async {
    final response = await _dio.get('/feedback', queryParameters: {
      if (status != null && status != 'ALL') 'status': status,
      if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      if (category != null && category != 'All categories')
        'category': category,
      if (role != null && role != 'All roles') 'role': role,
      if (dates != null) 'from': dates.start.toIso8601String(),
      if (dates != null)
        'to':
            DateTime(dates.end.year, dates.end.month, dates.end.day, 23, 59, 59)
                .toIso8601String(),
      'offset': offset,
      'limit': 30,
    });
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<Map<String, dynamic>> create(Map<String, dynamic> body) async =>
      Map<String, dynamic>.from(
          (await _dio.post('/feedback', data: body)).data as Map);

  Future<Map<String, dynamic>> update(
          String id, Map<String, dynamic> body) async =>
      Map<String, dynamic>.from(
          (await _dio.patch('/feedback/$id', data: body)).data as Map);

  Future<Map<String, dynamic>> reply(String id, String body,
          {bool internal = false}) async =>
      Map<String, dynamic>.from(
          (await _dio.post('/feedback/$id/messages', data: {
        'body': body,
        'internal': internal,
      }))
              .data as Map);
}
