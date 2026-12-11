import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../data/models/teacher_performance_models.dart';

class TeacherPerformanceRepository {
  Dio get _dio => DioClient.instance.client;

  Future<TeacherPerformanceDashboardModel> dashboard() async {
    try {
      final res = await _dio.get('/admin/teachers/performance/dashboard');
      return TeacherPerformanceDashboardModel.fromJson(
          res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<TeacherPerformanceDetailModel> detail(String id) async {
    try {
      final res = await _dio.get('/admin/teachers/$id/performance');
      return TeacherPerformanceDetailModel.fromJson(
          res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<ClassResultsModel> classResults() async {
    try {
      final res = await _dio.get('/admin/teachers/performance/class-results');
      return ClassResultsModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<MonthlyPerformanceModel> monthly(String month) async {
    try {
      final res = await _dio.get(
        '/admin/teachers/performance/monthly',
        queryParameters: {'month': month},
      );
      return MonthlyPerformanceModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}
