import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../data/models/settings_models.dart';

class SettingsRepository {
  Dio get _dio => DioClient.instance.client;

  Future<InstitutionProfileModel> getInstitution() async {
    try {
      final res = await _dio.get('/admin/settings/institution');
      return InstitutionProfileModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> updateInstitution(Map<String, dynamic> body) async {
    try {
      await _dio.put('/admin/settings/institution', data: body);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> updateAcademicYear({
    String? academicYear,
    DateTime? sessionStartDate,
    DateTime? sessionEndDate,
    List<String>? workingDays,
  }) async {
    try {
      await _dio.put('/admin/settings/academic-year', data: {
        if (academicYear != null) 'academicYear': academicYear,
        if (sessionStartDate != null)
          'sessionStartDate': sessionStartDate.toIso8601String(),
        if (sessionEndDate != null)
          'sessionEndDate': sessionEndDate.toIso8601String(),
        if (workingDays != null) 'workingDays': workingDays,
      });
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<AdminUserModel>> listUsers({
    String? search,
    String? role,
  }) async {
    try {
      final res = await _dio.get(
        '/admin/settings/users',
        queryParameters: {
          if (search != null && search.isNotEmpty) 'search': search,
          if (role != null) 'role': role,
        },
      );
      final raw = (res.data as List?) ?? [];
      return raw
          .map((e) => AdminUserModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> updateUserRole(String id, String role) async {
    try {
      await _dio.put('/admin/settings/users/$id/role', data: {'role': role});
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> deactivateUser(String id) async {
    try {
      await _dio.post('/admin/settings/users/$id/deactivate');
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> activateUser(String id) async {
    try {
      await _dio.post('/admin/settings/users/$id/activate');
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<AuditLogPageResult> auditLog({int page = 1, int limit = 50}) async {
    try {
      final res = await _dio.get(
        '/admin/settings/audit-log',
        queryParameters: {'page': page, 'limit': limit},
      );
      return AuditLogPageResult.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<NotificationPreferencesModel> getNotificationPreferences() async {
    try {
      final res = await _dio.get('/admin/settings/notification-preferences');
      return NotificationPreferencesModel.fromJson(
          res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> updateNotificationPreferences(
      NotificationPreferencesModel prefs) async {
    try {
      await _dio.put('/admin/settings/notification-preferences',
          data: prefs.toJson());
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}
