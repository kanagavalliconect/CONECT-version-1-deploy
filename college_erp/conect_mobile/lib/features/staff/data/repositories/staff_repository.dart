import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../models/staff_model.dart';

class StaffRepository {
  Dio get _dio => DioClient.instance.client;

  // ─── STAFF ───
  Future<StaffPaginatedResult> listStaff({
    String? role,
    String? status,
    String? department,
    String? search,
    String? overrideCollegeId,
    int page = 1,
    int take = 20,
  }) async {
    try {
      final res = await _dio.get('/staff', queryParameters: {
        if (role != null) 'role': role,
        if (status != null) 'status': status,
        if (department != null) 'department': department,
        if (search != null) 'search': search,
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
        'page': page,
        'take': take,
      });
      final data = res.data as Map<String, dynamic>;
      final raw = (data['data'] as List?) ?? [];
      final meta = data['meta'] as Map<String, dynamic>?;
      return StaffPaginatedResult(
        staff: raw.map((e) => StaffModel.fromJson(e as Map<String, dynamic>)).toList(),
        total: meta?['total'] ?? 0,
        page: meta?['page'] ?? 1,
        take: meta?['take'] ?? 20,
        totalPages: meta?['totalPages'] ?? 0,
        hasNext: meta?['hasNext'] ?? false,
        hasPrev: meta?['hasPrev'] ?? false,
      );
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<StaffModel> getStaff(String id, {String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/staff/$id', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return StaffModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<StaffModel> createStaff(Map<String, dynamic> body) async {
    try {
      final res = await _dio.post('/staff', data: body);
      return StaffModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<StaffModel> updateStaff(String id, Map<String, dynamic> body,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.patch('/staff/$id', data: body, queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return StaffModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Map<String, dynamic>> offboardStaff(String id,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.patch('/staff/$id/offboard', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return res.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Map<String, dynamic>> setActiveStaff(String id, bool active,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.patch(
        '/staff/$id/${active ? 'activate' : 'deactivate'}',
        queryParameters: {
          if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
        },
      );
      return res.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> deleteStaff(String id, {String? overrideCollegeId}) async {
    try {
      await _dio.delete('/staff/$id', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ─── LEAVE ───
  Future<StaffLeaveModel> applyLeave(Map<String, dynamic> body) async {
    try {
      final res = await _dio.post('/staff/leave', data: body);
      return StaffLeaveModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<StaffLeaveModel>> listLeaves({
    String? staffId,
    String? status,
    String? overrideCollegeId,
  }) async {
    try {
      final res = await _dio.get('/staff/leave', queryParameters: {
        if (staffId != null) 'staffId': staffId,
        if (status != null) 'status': status,
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      final raw = (res.data as List?) ?? [];
      return raw
          .map((e) => StaffLeaveModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Map<String, dynamic>> approveLeave(String leaveId,
      {required String status, String? reason, String? overrideCollegeId}) async {
    try {
      final res = await _dio.patch('/staff/leave/$leaveId/approve', data: {
        'status': status,
        if (reason != null) 'reason': reason,
      }, queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return res.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ─── PAYROLL ───
  Future<StaffPayrollModel> runPayroll(Map<String, dynamic> body,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.post('/staff/payroll', data: body, queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return StaffPayrollModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<StaffPayrollModel>> listPayroll({
    String? staffId,
    int? month,
    int? year,
    String? status,
    String? overrideCollegeId,
  }) async {
    try {
      final res = await _dio.get('/staff/payroll', queryParameters: {
        if (staffId != null) 'staffId': staffId,
        if (month != null) 'month': month,
        if (year != null) 'year': year,
        if (status != null) 'status': status,
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      final raw = (res.data as List?) ?? [];
      return raw
          .map((e) => StaffPayrollModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Map<String, dynamic>> payPayroll(String payrollId,
      {required String paymentRef, String? overrideCollegeId}) async {
    try {
      final res = await _dio.patch('/staff/payroll/$payrollId/pay',
          data: {'paymentRef': paymentRef}, queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return res.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ─── ATTENDANCE ───
  Future<StaffAttendanceModel> markAttendance(Map<String, dynamic> body,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.post('/staff/attendance', data: body, queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return StaffAttendanceModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<StaffAttendanceModel>> listAttendance({
    String? staffId,
    String? startDate,
    String? endDate,
    String? status,
    String? overrideCollegeId,
  }) async {
    try {
      final res = await _dio.get('/staff/attendance', queryParameters: {
        if (staffId != null) 'staffId': staffId,
        if (startDate != null) 'startDate': startDate,
        if (endDate != null) 'endDate': endDate,
        if (status != null) 'status': status,
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      final raw = (res.data as List?) ?? [];
      return raw
          .map((e) => StaffAttendanceModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ─── TEACHING ASSIGNMENTS (Teacher → Subject) ───
  Future<List<TeachingAssignmentModel>> listTeachingAssignments({
    String? staffId,
    String? courseOfferingId,
    String? semesterId,
    String? overrideCollegeId,
  }) async {
    try {
      final res = await _dio.get('/staff/teaching-assignments', queryParameters: {
        if (staffId != null) 'staffId': staffId,
        if (courseOfferingId != null) 'courseOfferingId': courseOfferingId,
        if (semesterId != null) 'semesterId': semesterId,
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      final raw = (res.data as List?) ?? [];
      return raw
          .map((e) => TeachingAssignmentModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<TeachingAssignmentModel> createTeachingAssignment(
      Map<String, dynamic> body,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.post('/staff/teaching-assignments', data: body,
          queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return TeachingAssignmentModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> deleteTeachingAssignment(String id,
      {String? overrideCollegeId}) async {
    try {
      await _dio.delete('/staff/teaching-assignments/$id', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ─── LOGIN / PASSWORD (admin only) ───
  Future<Map<String, dynamic>> createLogin(String staffId,
      {required String email,
      required String password,
      String? overrideCollegeId}) async {
    try {
      final res = await _dio.post(
        '/staff/$staffId/create-login',
        data: {'email': email, 'password': password},
        queryParameters: {
          if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
        },
      );
      return res.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Map<String, dynamic>> resetPassword(String staffId,
      {required String password, String? overrideCollegeId}) async {
    try {
      final res = await _dio.post(
        '/staff/$staffId/reset-password',
        data: {'password': password},
        queryParameters: {
          if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
        },
      );
      return res.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ─── STATS ───
  Future<StaffStatsModel> getStats({String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/staff/stats', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return StaffStatsModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}

class StaffPaginatedResult {
  final List<StaffModel> staff;
  final int total;
  final int page;
  final int take;
  final int totalPages;
  final bool hasNext;
  final bool hasPrev;

  StaffPaginatedResult({
    required this.staff,
    required this.total,
    required this.page,
    required this.take,
    required this.totalPages,
    required this.hasNext,
    required this.hasPrev,
  });
}
