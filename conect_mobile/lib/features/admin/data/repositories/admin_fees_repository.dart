import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../models/fee_models.dart';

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
          if (studentUserIds != null) 'studentUserIds': studentUserIds,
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

  Future<Map<String, dynamic>> collect(
    String id, {
    required int amount,
    required String paymentMode,
    String? note,
    String? reference,
    String? bankName,
    String? instrumentNumber,
    DateTime? instrumentDate,
    DateTime? collectedAt,
  }) async {
    try {
      final response = await _dio.post('/admin/fees/$id/collect', data: {
        'amount': amount,
        'paymentMode': paymentMode,
        if (note != null) 'note': note,
        if (reference != null) 'reference': reference,
        if (bankName != null) 'bankName': bankName,
        if (instrumentNumber != null) 'instrumentNumber': instrumentNumber,
        if (instrumentDate != null)
          'instrumentDate': instrumentDate.toIso8601String(),
        if (collectedAt != null) 'collectedAt': collectedAt.toIso8601String(),
      });
      return Map<String, dynamic>.from(response.data as Map);
    } on DioException catch (e) {
      final statusCode = e.response?.statusCode;
      if (statusCode != null && statusCode >= 500) {
        final payload = e.response?.data;
        final rawMessage = payload is Map ? payload['message'] : null;
        final serverMessage = rawMessage is List
            ? rawMessage.join(', ')
            : rawMessage?.toString().trim();

        if (serverMessage != null &&
            serverMessage.isNotEmpty &&
            serverMessage.toLowerCase() != 'internal server error') {
          throw UserFacingNetworkException(
            'Fee collection failed: $serverMessage (HTTP $statusCode).',
          );
        }

        throw UserFacingNetworkException(
          'Fee collection failed on the server (HTTP $statusCode).',
        );
      }
      throw DioClient.handleError(e);
    }
  }

  Future<List<PendingFeePaymentModel>> pendingPayments() async {
    try {
      final response = await _dio.get('/admin/fees/payments/pending');
      final data = Map<String, dynamic>.from(response.data as Map);
      final rows = data['items'] as List? ?? const [];
      return rows
          .map((row) => PendingFeePaymentModel.fromJson(
                Map<String, dynamic>.from(row as Map),
              ))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Map<String, dynamic>> transactionReport({
    required DateTime from,
    required DateTime to,
  }) async {
    try {
      final response = await _dio.get(
        '/admin/fees/payments/report',
        queryParameters: {
          'from': _dayStart(from).toUtc().toIso8601String(),
          'to': _dayStart(to.add(const Duration(days: 1)))
              .toUtc()
              .toIso8601String(),
        },
      );
      return Map<String, dynamic>.from(response.data as Map);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  DateTime _dayStart(DateTime date) => DateTime(date.year, date.month, date.day);

  Future<void> verifyPayment(String paymentId) async {
    try {
      await _dio.patch('/admin/fees/payments/$paymentId/verify');
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> rejectPayment(String paymentId, String reason) async {
    try {
      await _dio.patch(
        '/admin/fees/payments/$paymentId/reject',
        data: {'reason': reason},
      );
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
