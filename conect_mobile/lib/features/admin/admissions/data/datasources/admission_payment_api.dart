import '../../../../core/network/dio_client.dart';
import '../models/admission_payment_model.dart';

class AdmissionPaymentApi {
  final _dio = DioClient.instance.client;

  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) {
      if (data['data'] is Map) {
        return Map<String, dynamic>.from(data['data'] as Map);
      }
      return data;
    }

    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      if (map['data'] is Map) {
        return Map<String, dynamic>.from(map['data'] as Map);
      }
      return map;
    }

    throw const FormatException('Invalid payment response.');
  }

  List<dynamic> _asList(dynamic data) {
    if (data is List) return data;

    if (data is Map) {
      if (data['data'] is List) return data['data'] as List;
      if (data['items'] is List) return data['items'] as List;
    }

    throw const FormatException('Invalid payment list response.');
  }

  Future<List<AdmissionPaymentModel>> getApplicationPayments(
    String applicationId,
  ) async {
    final response = await _dio.get(
      '/admin/admissions/applications/$applicationId/payments',
    );

    return _asList(response.data)
        .map((item) => AdmissionPaymentModel.fromJson(
              Map<String, dynamic>.from(item as Map),
            ))
        .toList();
  }

  Future<List<AdmissionPaymentModel>> getMyPayments() async {
    final response = await _dio.get(
      '/student/admissions/payments',
    );

    return _asList(response.data)
        .map((item) => AdmissionPaymentModel.fromJson(
              Map<String, dynamic>.from(item as Map),
            ))
        .toList();
  }

  Future<Map<String, dynamic>> initiatePayment({
    required String applicationId,
    required double amount,
  }) async {
    final response = await _dio.post(
      '/student/admissions/applications/$applicationId/payments',
      data: {
        'amount': amount,
      },
    );

    return _asMap(response.data);
  }

  Future<AdmissionPaymentModel> getPaymentDetails(
    String paymentId,
  ) async {
    final response = await _dio.get(
      '/student/admissions/payments/$paymentId',
    );

    return AdmissionPaymentModel.fromJson(
      _asMap(response.data),
    );
  }

  Future<Map<String, dynamic>> verifyPayment({
    required String paymentId,
    required String gatewayOrderId,
    required String gatewayPaymentId,
    required String gatewaySignature,
  }) async {
    final response = await _dio.post(
      '/student/admissions/payments/$paymentId/verify',
      data: {
        'gatewayOrderId': gatewayOrderId,
        'gatewayPaymentId': gatewayPaymentId,
        'gatewaySignature': gatewaySignature,
      },
    );

    return _asMap(response.data);
  }

  Future<Map<String, dynamic>> getReceipt(
    String paymentId,
  ) async {
    final response = await _dio.get(
      '/student/admissions/payments/$paymentId/receipt',
    );

    return _asMap(response.data);
  }

  Future<List<AdmissionPaymentModel>> getAdminPayments({
    String? status,
    String? academicYear,
  }) async {
    final response = await _dio.get(
      '/admin/admissions/payments',
      queryParameters: {
        if (status != null && status != 'ALL') 'status': status,
        if (academicYear != null) 'academicYear': academicYear,
      },
    );

    return _asList(response.data)
        .map((item) => AdmissionPaymentModel.fromJson(
              Map<String, dynamic>.from(item as Map),
            ))
        .toList();
  }
}