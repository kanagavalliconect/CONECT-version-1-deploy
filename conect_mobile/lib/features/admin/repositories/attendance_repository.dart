import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../data/models/attendance_models.dart';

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

  Future<DailyAttendanceModel> daily({
    required String classRoomId,
    required DateTime date,
  }) async {
    try {
      final dateStr =
          '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      final res = await _dio.get(
        '/admin/attendance/daily',
        queryParameters: {'classRoomId': classRoomId, 'date': dateStr},
      );
      return DailyAttendanceModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> markDaily({
    required String classRoomId,
    required DateTime date,
    required List<Map<String, String>> records, // {studentUserId, status}
  }) async {
    try {
      final dateStr =
          '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      await _dio.post('/admin/attendance/daily', data: {
        'classRoomId': classRoomId,
        'date': dateStr,
        'records': records,
      });
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<MonthlyAttendanceModel> monthly({
    required String classRoomId,
    required String month, // "2026-11"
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
