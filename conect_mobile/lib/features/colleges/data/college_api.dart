import 'package:dio/dio.dart';
import '../../../core/network/dio_client.dart';
import 'college_models.dart';

class CollegeApi {
  CollegeApi._();
  static final CollegeApi instance = CollegeApi._();

  Dio get _dio => DioClient.instance.client;

  // ── List & stats ──
  Future<List<CollegeListItem>> list() async {
    final res = await _dio.get('/colleges');
    final list = (res.data as List).cast<Map<String, dynamic>>();
    return list.map(CollegeListItem.fromJson).toList();
  }

  Future<CollegeStats> stats() async {
    final res = await _dio.get('/colleges/stats');
    return CollegeStats.fromJson(res.data as Map<String, dynamic>);
  }

  // ── Code & email availability ──
  Future<String> generateCode() async {
    final res = await _dio.get('/colleges/generate-code');
    return (res.data['code'] ?? '').toString();
  }

  Future<bool> checkCode(String code) async {
    final res = await _dio.get(
      '/colleges/check-code',
      queryParameters: {'code': code},
    );
    return res.data['available'] == true;
  }

  Future<bool> checkAdminEmail(String email) async {
    final res = await _dio.get(
      '/colleges/check-admin-email',
      queryParameters: {'email': email},
    );
    return res.data['available'] == true;
  }

  // ── Create ──
  Future<Map<String, dynamic>> create(Map<String, dynamic> body) async {
    final res = await _dio.post('/colleges', data: body);
    return res.data as Map<String, dynamic>;
  }

  // ── Detail ──
  Future<Map<String, dynamic>> detail(String id) async {
    final res = await _dio.get('/colleges/$id');
    return res.data as Map<String, dynamic>;
  }

  // ── Status ──
  Future<void> updateStatus(String id, String status) async {
    await _dio.post('/colleges/$id/status', data: {'status': status});
  }

  // ── Modules ──
  Future<Map<String, dynamic>> modulesFor(String id) async {
    final res = await _dio.get('/colleges/$id/modules');
    return res.data as Map<String, dynamic>;
  }

  Future<List<ModuleItem>> moduleCatalog() async {
    final res = await _dio.get('/colleges/modules/catalog');
    return (res.data as List)
        .cast<Map<String, dynamic>>()
        .map(ModuleItem.fromJson)
        .toList();
  }

  Future<void> toggleModule(
    String collegeId,
    String moduleKey,
    bool enabled, {
    int? amountPaid,
    String? remarks,
  }) async {
    await _dio.post(
      '/colleges/$collegeId/modules/$moduleKey/toggle',
      data: {
        'enabled': enabled,
        if (amountPaid != null) 'amountPaid': amountPaid,
        if (remarks != null) 'remarks': remarks,
      },
    );
  }

  // ── Admins ──
  Future<List<Map<String, dynamic>>> adminsFor(String id) async {
    final res = await _dio.get('/colleges/$id/admins');
    return (res.data as List).cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> createAdmin(
    String collegeId, {
    required String name,
    required String email,
    required String password,
    String role = 'COLLEGE_ADMIN',
  }) async {
    final res = await _dio.post('/colleges/$collegeId/admin', data: {
      'name': name,
      'email': email,
      'password': password,
      'role': role,
    });
    return res.data as Map<String, dynamic>;
  }

  // ── Payments & activity ──
  Future<void> resetAdminPassword(
    String collegeId, {
    required String adminId,
    required String newPassword,
  }) async {
    await _dio.post('/colleges/$collegeId/admin/reset-password', data: {
      'adminId': adminId,
      'newPassword': newPassword,
    });
  }
  Future<List<Map<String, dynamic>>> paymentsFor(String id) async {
    final res = await _dio.get('/colleges/$id/payments');
    final body = res.data as Map<String, dynamic>;
    return (body['payments'] as List).cast<Map<String, dynamic>>();
  }

  Future<List<Map<String, dynamic>>> activityFor(String id) async {
    final res = await _dio.get('/colleges/$id/activity');
    final body = res.data as Map<String, dynamic>;
    return (body['logs'] as List).cast<Map<String, dynamic>>();
  }
}
