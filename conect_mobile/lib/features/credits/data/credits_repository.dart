import 'package:dio/dio.dart';
import 'dart:typed_data';
import '../../../core/network/dio_client.dart';

class CreditsRepository {
  CreditsRepository([Dio? dio]) : _dio = dio ?? DioClient.instance.client;
  final Dio _dio;

  dynamic _data(Response<dynamic> response) => response.data is Map && response.data['data'] != null ? response.data['data'] : response.data;
  Future<Map<String, dynamic>> dashboard({String? childId}) async => Map<String, dynamic>.from(_data(await _dio.get('/credits/dashboard', queryParameters: {if (childId != null) 'childId': childId})) as Map);
  Future<List<Map<String, dynamic>>> children() async {
    final data = _data(await _dio.get('/credits/children'));
    return data is List ? data.map((row) => Map<String, dynamic>.from(row as Map)).toList() : [];
  }
  Future<List<Map<String, dynamic>>> students({String search = ''}) async {
    final data = _data(await _dio.get('/credits/students', queryParameters: {if (search.isNotEmpty) 'search': search, 'limit': 100}));
    final items = data is Map ? data['items'] : data;
    return items is List ? items.map((row) => Map<String, dynamic>.from(row as Map)).toList() : [];
  }
  Future<List<Map<String, dynamic>>> categories() async {
    final data = _data(await _dio.get('/credits/categories'));
    return data is List ? data.map((row) => Map<String, dynamic>.from(row as Map)).toList() : [];
  }
  Future<List<Map<String, dynamic>>> milestones() async {
    final data = _data(await _dio.get('/credits/milestones'));
    return data is List ? data.map((row) => Map<String, dynamic>.from(row as Map)).toList() : [];
  }
  Future<List<Map<String, dynamic>>> transactions({String? childId}) async {
    final data = _data(await _dio.get('/credits/transactions', queryParameters: {if (childId != null) 'childId': childId, 'limit': 100}));
    final items = data is Map ? data['items'] : data;
    return items is List ? items.map((row) => Map<String, dynamic>.from(row as Map)).toList() : [];
  }
  Future<List<Map<String, dynamic>>> leaderboard({String period = 'all', String? classRoomId}) async {
    final data = _data(await _dio.get('/credits/leaderboard', queryParameters: {'period': period, if (classRoomId != null) 'classRoomId': classRoomId, 'limit': 30}));
    final items = data is Map ? data['items'] : data;
    return items is List ? items.map((row) => Map<String, dynamic>.from(row as Map)).toList() : [];
  }
  Future<List<Map<String, dynamic>>> requests({String status = 'ALL'}) async {
    final data = _data(await _dio.get('/credits/requests', queryParameters: {'status': status, 'limit': 100}));
    final items = data is Map ? data['items'] : data;
    return items is List ? items.map((row) => Map<String, dynamic>.from(row as Map)).toList() : [];
  }
  Future<void> award(Map<String, dynamic> body) async { await _dio.post('/credits/awards', data: body); }
  Future<void> request(Map<String, dynamic> body) async { await _dio.post('/credits/requests', data: body); }
  Future<void> approve(String id, {int? points}) async { await _dio.patch('/credits/requests/$id/approve', data: {if (points != null) 'approvedPoints': points}); }
  Future<void> reject(String id, String reason) async { await _dio.patch('/credits/requests/$id/reject', data: {'reason': reason}); }
  Future<void> revoke(String id, String reason) async { await _dio.post('/credits/transactions/$id/revoke', data: {'reason': reason}); }
  Future<String> uploadEvidence({required Uint8List bytes, required String name}) async {
    final response = await _dio.post('/credits/evidence', data: FormData.fromMap({'file': MultipartFile.fromBytes(bytes, filename: name)}));
    return _data(response)['evidenceUrl'] as String;
  }
}
