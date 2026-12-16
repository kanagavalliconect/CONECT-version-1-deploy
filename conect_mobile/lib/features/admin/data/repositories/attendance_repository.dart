import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../models/attendance_models.dart';

class AttendanceRepository {
  Dio get _dio => DioClient.instance.client;

  Future<AttendanceDashboardModel> dashboard() async {
    try {
      final res = await _dio.get('/admin/attendance/dashboard');
      return AttendanceDashboardModel.fromJson(
          res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Map<String, dynamic>> teacherRecords({
    required DateTime date,
    String session = 'MORNING',
    String? teacherId,
    String? department,
  }) async {
    try {
      final dateStr =
          '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      final response = await _dio.get(
        '/admin/attendance/teachers',
        queryParameters: {
          'date': dateStr,
          'session': session,
          if (teacherId != null && teacherId.isNotEmpty) 'teacherId': teacherId,
          if (department != null && department.isNotEmpty)
            'department': department,
        },
      );
      final data = response.data;
      if (data is Map) return Map<String, dynamic>.from(data);
      return <String, dynamic>{};
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> updateTeacherLateCutoff(String lateAfter) async {
    try {
      await _dio.put('/admin/attendance/teachers/late-cutoff',
          data: {'lateAfter': lateAfter});
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> markTeacherAttendance({
    required String teacherId,
    required DateTime date,
    String session = 'MORNING',
    required String status,
  }) async {
    try {
      final dateStr =
          '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      await _dio.put('/admin/attendance/teachers/mark', data: {
        'teacherId': teacherId,
        'date': dateStr,
        'session': session,
        'status': status,
      });
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<DailyAttendanceModel> daily({
    required String classRoomId,
    required DateTime date,
    String session = 'MORNING',
  }) async {
    try {
      final dateStr =
          '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      final res = await _dio.get(
        '/admin/attendance/daily',
        queryParameters: {
          'classRoomId': classRoomId,
          'date': dateStr,
          'session': session,
        },
      );
      return DailyAttendanceModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> markDaily({
    required String classRoomId,
    required DateTime date,
    String session = 'MORNING',
    required List<Map<String, String>> records,
  }) async {
    try {
      final dateStr =
          '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      await _dio.post('/admin/attendance/daily', data: {
        'classRoomId': classRoomId,
        'date': dateStr,
        'session': session,
        'records': records,
      });
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<MonthlyAttendanceModel> monthly({
    required String classRoomId,
    required String month,
  }) async {
    try {
      final res = await _dio.get(
        '/admin/attendance/monthly',
        queryParameters: {'classRoomId': classRoomId, 'month': month},
      );
      return MonthlyAttendanceModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<CorrectionLogModel>> corrections() async {
    try {
      final res = await _dio.get('/admin/attendance/corrections');
      final raw = (res.data as List?) ?? [];
      return raw
          .map((e) => CorrectionLogModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> correct(String attendanceId,
      {required String status, String? note}) async {
    try {
      await _dio.post('/admin/attendance/corrections/$attendanceId',
          data: {'status': status, if (note != null) 'note': note});
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}
