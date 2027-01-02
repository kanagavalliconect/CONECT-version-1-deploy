import 'package:dio/dio.dart' show Dio;
import '../../../core/network/dio_client.dart';
import '../../college_academic/data/college_academic_api.dart';
import 'college_models.dart';

class CollegeApi {
  CollegeApi._();
  static final CollegeApi instance = CollegeApi._();

  Dio get _dio => DioClient.instance.client;

  // Delegate to CollegeAcademicApi for academic year/term management
  CollegeAcademicApi get _academicApi => CollegeAcademicApi.instance;

  // ─────────────────────────────────────────────────────────────
  // LIST & STATS
  // ─────────────────────────────────────────────────────────────
  Future<List<CollegeListItem>> list() async {
    final res = await _dio.get('/colleges');
    final list = (res.data as List).cast<Map<String, dynamic>>();
    return list.map(CollegeListItem.fromJson).toList();
  }

  Future<CollegeStats> stats() async {
    final res = await _dio.get('/colleges/stats');
    return CollegeStats.fromJson(res.data as Map<String, dynamic>);
  }

  // ─────────────────────────────────────────────────────────────
  // CODE & EMAIL AVAILABILITY
  // ─────────────────────────────────────────────────────────────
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

  // ─────────────────────────────────────────────────────────────
  // CREATE
  // ─────────────────────────────────────────────────────────────
  Future<Map<String, dynamic>> create(Map<String, dynamic> body) async {
    final res = await _dio.post('/colleges', data: body);
    return res.data as Map<String, dynamic>;
  }

  // ─────────────────────────────────────────────────────────────
  // DETAIL
  // ─────────────────────────────────────────────────────────────
  Future<Map<String, dynamic>> detail(String id) async {
    final res = await _dio.get('/colleges/$id');
    return res.data as Map<String, dynamic>;
  }

  // ─────────────────────────────────────────────────────────────
  // MY COLLEGE (college admin self-service)
  // ─────────────────────────────────────────────────────────────
  Future<Map<String, dynamic>> me() async {
    final res = await _dio.get('/colleges/me');
    return res.data as Map<String, dynamic>;
  }

  // ─────────────────────────────────────────────────────────────
  // COLLEGE STATS (Dashboard)
  // ─────────────────────────────────────────────────────────────
  Future<Map<String, dynamic>> collegeStats(String collegeId,
      {String? date}) async {
    final res = await _dio.get('/colleges/$collegeId/stats',
        queryParameters: {
          if (date != null) 'date': date,
        });
    return res.data as Map<String, dynamic>;
  }

  /// Same endpoint used by the Attendance Management page (inside dashboard)
  /// that already returns correct present/absent/late counts.
  Future<Map<String, dynamic>> collegeOverallStats(String collegeId,
      {String? date}) async {
    final res = await _dio.get('/colleges/$collegeId/attendance/overall-stats',
        queryParameters: {
          if (date != null) 'date': date,
        });
    return res.data as Map<String, dynamic>;
  }

  // ─────────────────────────────────────────────────────────────
  // STATUS
  // ─────────────────────────────────────────────────────────────
  Future<void> updateStatus(String id, String status) async {
    await _dio.post('/colleges/$id/status', data: {'status': status});
  }

  Future<void> deleteCollege(String id, {bool force = false}) async {
    await _dio.delete('/colleges/$id', queryParameters: {'force': force ? 'true' : 'false'});
  }

  // ─────────────────────────────────────────────────────────────
  // MODULES
  // ─────────────────────────────────────────────────────────────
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

  // ─────────────────────────────────────────────────────────────
  // ADMINS
  // ─────────────────────────────────────────────────────────────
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

  // ─────────────────────────────────────────────────────────────
  // ADMIN PASSWORD RESET (Super Admin only)
  // ─────────────────────────────────────────────────────────────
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

  // ─────────────────────────────────────────────────────────────
  // PAYMENTS & ACTIVITY
  // ─────────────────────────────────────────────────────────────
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

  // ─────────────────────────────────────────────────────────────
  // PROFILE UPDATE
  // ─────────────────────────────────────────────────────────────
  Future<Map<String, dynamic>> updateProfile(String id, Map<String, dynamic> body) async {
    final res = await _dio.patch('/colleges/$id/profile', data: body);
    return res.data as Map<String, dynamic>;
  }

  // ─────────────────────────────────────────────────────────────
  // ACADEMIC YEAR MANAGEMENT (delegated to CollegeAcademicApi)
  // ─────────────────────────────────────────────────────────────
  Future<List<Map<String, dynamic>>> academicYears(String collegeId) async {
    final years = await _academicApi.listAcademicYears(collegeId);
    return years.map((y) => y.toJson()).toList();
  }

  Future<Map<String, dynamic>> createAcademicYear(
    String collegeId, {
    required String name,
    required String startDate,
    required String endDate,
    bool? isCurrent,
    String? status,
  }) async {
    final year = await _academicApi.createAcademicYear(
      collegeId: collegeId,
      name: name,
      startDate: startDate,
      endDate: endDate,
      isCurrent: isCurrent,
      status: status,
    );
    return year.toJson();
  }

  Future<Map<String, dynamic>> updateAcademicYear(
    String collegeId,
    String yearId, {
    String? name,
    String? startDate,
    String? endDate,
    bool? isCurrent,
    String? status,
  }) async {
    final year = await _academicApi.updateAcademicYear(
      collegeId: collegeId,
      yearId: yearId,
      name: name,
      startDate: startDate,
      endDate: endDate,
      isCurrent: isCurrent,
      status: status,
    );
    return year.toJson();
  }

  Future<void> deleteAcademicYear(String collegeId, String yearId) async {
    await _academicApi.deleteAcademicYear(collegeId, yearId);
  }

  // ─────────────────────────────────────────────────────────────
  // TERM MANAGEMENT (delegated to CollegeAcademicApi)
  // ─────────────────────────────────────────────────────────────
  Future<List<Map<String, dynamic>>> terms(String collegeId, String yearId) async {
    final termList = await _academicApi.listTerms(collegeId, yearId);
    return termList.map((t) => t.toJson()).toList();
  }

  Future<Map<String, dynamic>> createTerm(
    String collegeId, String yearId, {
    required String name,
    required String startDate,
    required String endDate,
    bool? isCurrent,
    String? status,
  }) async {
    final term = await _academicApi.createTerm(
      collegeId: collegeId,
      academicYearId: yearId,
      name: name,
      startDate: startDate,
      endDate: endDate,
      isCurrent: isCurrent,
      status: status,
    );
    return term.toJson();
  }

  Future<Map<String, dynamic>> updateTerm(
    String collegeId, String yearId, String termId, {
    String? name,
    String? startDate,
    String? endDate,
    bool? isCurrent,
    String? status,
  }) async {
    final term = await _academicApi.updateTerm(
      collegeId: collegeId,
      academicYearId: yearId,
      termId: termId,
      name: name,
      startDate: startDate,
      endDate: endDate,
      isCurrent: isCurrent,
      status: status,
    );
    return term.toJson();
  }

  Future<void> deleteTerm(String collegeId, String yearId, String termId) async {
    await _academicApi.deleteTerm(collegeId, termId);
  }
}