import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../data/models/fee_models.dart';

class AdminFeesRepository {
  Dio get _dio => DioClient.instance.client;

  Future<FeeDashboardModel> dashboard() async {
    try {
      final res = await _dio.get('/admin/fees/dashboard');
      return FeeDashboardModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }


  Future<Map<String, dynamic>> assignableStudents() async {
    try {
      final res = await _dio.get('/admin/fees/assignable-students');
      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Map<String, dynamic>> assignFees({
    required String title,
    required String category,
    required int amount,
    required DateTime dueDate,
    required String assignTo,
    String? classRoomId,
    List<String>? studentUserIds,
    List<Map<String, dynamic>>? installments,
  }) async {
    try {
      final res = await _dio.post(
        '/admin/fees/assign',
        data: {
          'title': title,
          'category': category,
          'amount': amount,
          'dueDate': dueDate.toIso8601String(),
          'assignTo': assignTo,
          if (classRoomId != null) 'classRoomId': classRoomId,
          if (studentUserIds != null)
            'studentUserIds': studentUserIds,
          if (installments != null && installments.isNotEmpty)
            'installments': installments,
        },
      );

      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Map<String, dynamic>> assignmentHistory() async {
    try {
      final res = await _dio.get('/admin/fees/assignments');
      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }


  Future<FeeListPageResult> list({
    String? status,
    String? search,
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final res = await _dio.get(
        '/admin/fees',
        queryParameters: {
          if (status != null) 'status': status,
          if (search != null && search.isNotEmpty) 'search': search,
          'page': page,
          'limit': limit,
        },
      );
      return FeeListPageResult.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<FeeDetailModel> detail(String id) async {
    try {
      final res = await _dio.get('/admin/fees/$id');
      return FeeDetailModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> collect(String id, {String? paymentMode, String? note}) async {
    try {
      await _dio.post('/admin/fees/$id/collect', data: {
        if (paymentMode != null) 'paymentMode': paymentMode,
        if (note != null) 'note': note,
      });
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<String> create({
    required String studentUserId,
    required String title,
    required int amount,
    required DateTime dueDate,
    String? status,
  }) async {
    try {
      final res = await _dio.post('/admin/fees', data: {
        'studentUserId': studentUserId,
        'title': title,
        'amount': amount,
        'dueDate': dueDate.toIso8601String(),
        if (status != null) 'status': status,
      });
      return (res.data as Map)['id']?.toString() ?? '';
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<FeeAnalyticsModel> analytics() async {
    try {
      final res = await _dio.get('/admin/fees/analytics/summary');
      return FeeAnalyticsModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}
