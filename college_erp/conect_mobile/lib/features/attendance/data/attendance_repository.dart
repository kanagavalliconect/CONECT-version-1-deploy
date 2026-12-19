import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';
import 'attendance_models.dart';
import 'attendance_report_models.dart';

class AttendanceRepository {
  final Dio _dio = DioClient.instance.client;

  String _base(String collegeId) => '/colleges/$collegeId/attendance';

  // ── Daily ────────────────────────────────────────────────
  Future<List<AttendanceRosterEntry>> getDaily({
    required String collegeId,
    required String courseOfferingId,
    required String semesterId,
    required String date,
  }) async {
    try {
      final res = await _dio.get('${_base(collegeId)}/daily', queryParameters: {
        'courseOfferingId': courseOfferingId,
        'semesterId': semesterId,
        'date': date,
      });
      final data = res.data as Map<String, dynamic>;
      final raw = (data['records'] as List?) ?? [];
      return raw
          .map((e) => AttendanceRosterEntry.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> markDaily({
    required String collegeId,
    required String courseOfferingId,
    required String semesterId,
    required String date,
    required List<Map<String, dynamic>> records,
  }) async {
    try {
      await _dio.post('${_base(collegeId)}/daily', data: {
        'courseOfferingId': courseOfferingId,
        'semesterId': semesterId,
        'date': date,
        'records': records,
      });
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<AttendanceStatsModel> getStats({
    required String collegeId,
    required String courseOfferingId,
    required String semesterId,
    required String date,
  }) async {
    try {
      final res = await _dio.get('${_base(collegeId)}/stats', queryParameters: {
        'courseOfferingId': courseOfferingId,
        'semesterId': semesterId,
        'date': date,
      });
      return AttendanceStatsModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<AttendanceStatsModel> getOverallStats({
    required String collegeId,
    required String date,
  }) async {
    try {
      final res = await _dio.get('${_base(collegeId)}/overall-stats', queryParameters: {
        'date': date,
      });
      return AttendanceStatsModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ── Period ───────────────────────────────────────────────
  Future<List<AttendanceRosterEntry>> getPeriod({
    required String collegeId,
    required String courseOfferingId,
    required String semesterId,
    required String subjectId,
    required String date,
    required int period,
  }) async {
    try {
      final res = await _dio.get('${_base(collegeId)}/period', queryParameters: {
        'courseOfferingId': courseOfferingId,
        'semesterId': semesterId,
        'subjectId': subjectId,
        'date': date,
        'period': period,
      });
      final data = res.data as Map<String, dynamic>;
      final raw = (data['records'] as List?) ?? [];
      return raw
          .map((e) => AttendanceRosterEntry.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> markPeriod({
    required String collegeId,
    required String courseOfferingId,
    required String semesterId,
    required String subjectId,
    required String date,
    required int period,
    required List<Map<String, dynamic>> records,
  }) async {
    try {
      await _dio.post('${_base(collegeId)}/period', data: {
        'courseOfferingId': courseOfferingId,
        'semesterId': semesterId,
        'subjectId': subjectId,
        'date': date,
        'period': period,
        'records': records,
      });
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ── Student history ──────────────────────────────────────
  Future<StudentHistoryModel> getStudentHistory({
    required String collegeId,
    required String studentId,
    String? from,
    String? to,
  }) async {
    try {
      final res = await _dio.get(
        '${_base(collegeId)}/student/$studentId',
        queryParameters: {
          if (from != null) 'from': from,
          if (to != null) 'to': to,
        },
      );
      return StudentHistoryModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ── Shortage ─────────────────────────────────────────────
  Future<ShortageResult> getShortage({
    required String collegeId,
    required String courseOfferingId,
    required String semesterId,
  }) async {
    try {
      final res = await _dio.get('${_base(collegeId)}/shortage', queryParameters: {
        'courseOfferingId': courseOfferingId,
        'semesterId': semesterId,
      });
      return ShortageResult.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ── Settings ─────────────────────────────────────────────
  Future<AttendanceSettingsModel> getSettings(String collegeId) async {
    try {
      final res = await _dio.get('${_base(collegeId)}/settings');
      return AttendanceSettingsModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> saveSettings({
    required String collegeId,
    required AttendanceSettingsModel settings,
  }) async {
    try {
      await _dio.put('${_base(collegeId)}/settings', data: settings.toJson());
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ── Reports ──────────────────────────────────────────────
  Future<AttendanceReport> fetchReport({
    required String collegeId,
    required String report,
    Map<String, String> filters = const {},
  }) async {
    try {
      final res = await _dio.get(
        '${_base(collegeId)}/reports/$report',
        queryParameters: filters,
      );
      return AttendanceReport.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}