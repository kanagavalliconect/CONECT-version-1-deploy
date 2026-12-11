import 'package:dio/dio.dart';

class AdmissionsPaymentApi {
  final Dio dio;

  AdmissionsPaymentApi(this.dio);

  Future<dynamic> _get(String path) async {
    try {
      return (await dio.get(path)).data;
    } on DioException catch (error) {
      throw Exception(_message(error, 'Unable to load admission data.'));
    }
  }

  Future<dynamic> _send(String method, String path, {Object? data}) async {
    try {
      final response = switch (method) {
        'POST' => await dio.post(path, data: data),
        'PATCH' => await dio.patch(path, data: data),
        _ => throw ArgumentError.value(method, 'method'),
      };
      return response.data;
    } on DioException catch (error) {
      throw Exception(_message(error, 'Unable to update admission data.'));
    }
  }

  String _message(DioException error, String fallback) {
    final responseData = error.response?.data;
    if (responseData is Map && responseData['message'] != null) {
      return responseData['message'].toString();
    }
    return fallback;
  }

  Future<dynamic> getApplication(String applicationId) =>
      _get('/admin/admissions/applications/$applicationId');

  Future<dynamic> getApplications({String? status, String? search}) async {
    try {
      return (await dio.get(
        '/admin/admissions/applications',
        queryParameters: {
          if (status != null && status.isNotEmpty) 'status': status,
          if (search != null && search.isNotEmpty) 'search': search,
        },
      ))
          .data;
    } on DioException catch (error) {
      throw Exception(_message(error, 'Unable to load applications.'));
    }
  }

  Future<dynamic> enrollStudent(String applicationId) =>
      _send('POST', '/admin/admissions/applications/$applicationId/enroll');

  Future<dynamic> generateAdmissionFee({
    required String applicationId,
    required int amount,
  }) =>
      _send(
        'POST',
        '/admin/admissions/applications/$applicationId/generate-fee',
        data: {'amount': amount},
      );

  Future<dynamic> verifyAdmissionPayment(String applicationId) => _send(
        'PATCH',
        '/admin/admissions/applications/$applicationId/verify-payment',
      );

  Future<dynamic> getFees() => _get('/admin/fees');

  Future<dynamic> getAdmissionFee(String applicationId) =>
      _get('/admin/admissions/applications/$applicationId/admission-fee');

  Future<dynamic> getFeeDetails(String feeId) => _get('/admin/fees/$feeId');

  Future<dynamic> collectAdmissionFee({
    required String feeId,
    required int amount,
    required String paymentMode,
    String? note,
  }) =>
      _send(
        'POST',
        '/admin/fees/$feeId/collect',
        data: {
          'amount': amount,
          'paymentMode': paymentMode,
          if (note != null) 'note': note,
        },
      );
}
