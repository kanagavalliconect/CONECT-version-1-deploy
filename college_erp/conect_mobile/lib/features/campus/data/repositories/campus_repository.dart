import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../models/campus_models.dart';

class CampusRepository {
  // ✅ .client — not the wrapper itself
  Dio get _dio => DioClient.instance.client;

  Future<Map<String, dynamic>> getFees() async {
    try {
      final res = await _dio.get('/campus/fees');
      final data = res.data as Map<String, dynamic>;
      return {
        'fees': (data['fees'] as List? ?? [])
            .map((j) => FeeModel.fromJson(j as Map<String, dynamic>))
            .toList(),
        'totalPending': data['totalPending'] ?? 0,
        'totalOverdue': data['totalOverdue'] ?? 0,
      };
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Map<String, dynamic>> getAttendance() async {
    try {
      final res = await _dio.get('/campus/attendance');
      final data = res.data as Map<String, dynamic>;
      return {
        'records': (data['records'] as List? ?? [])
            .map((j) => AttendanceRecord.fromJson(j as Map<String, dynamic>))
            .toList(),
        'percent': data['percent'] ?? 0,
        'total': data['total'] ?? 0,
        'present': data['present'] ?? 0,
      };
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<HomeworkModel>> getHomework() async {
    try {
      final res = await _dio.get('/campus/homework');
      final list = (res.data as List?) ?? [];
      return list
          .map((j) => HomeworkModel.fromJson(j as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}