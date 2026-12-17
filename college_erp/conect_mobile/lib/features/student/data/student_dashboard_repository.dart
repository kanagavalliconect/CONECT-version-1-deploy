import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import 'student_dashboard_model.dart';

/// Loads the logged-in student's own dashboard data.
/// The backend scopes everything to the authenticated student token.
class StudentDashboardRepository {
  Dio get _dio => DioClient.instance.client;

  Future<StudentDashboardData> load() async {
    try {
      final res = await _dio.get('/me/dashboard');
      return StudentDashboardData.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  /// Loads the logged-in student's full weekly timetable (self-scoped).
  Future<StudentTimetableData> loadTimetable() async {
    try {
      final res = await _dio.get('/me/timetable');
      return StudentTimetableData.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  /// Full daily attendance (self-scoped) — [{id,date,status}].
  Future<List<Map<String, dynamic>>> attendance() async {
    try {
      final res = await _dio.get('/me/attendance');
      final data = (res.data as List?) ?? [];
      return data.map((e) => (e as Map).cast<String, dynamic>()).toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  /// Full period-wise attendance (self-scoped).
  Future<List<Map<String, dynamic>>> periodAttendance() async {
    try {
      final res = await _dio.get('/me/period-attendance');
      final data = (res.data as List?) ?? [];
      return data.map((e) => (e as Map).cast<String, dynamic>()).toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  /// Teachers assigned to the student's enrolled classes, grouped by department.
  Future<Map<String, dynamic>> getMyTeachers() async {
    try {
      final res = await _dio.get('/me/teachers');
      return res.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}