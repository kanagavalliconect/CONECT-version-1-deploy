
import 'package:dio/dio.dart';

class AdmissionsPaymentApi {
  final Dio dio;

  AdmissionsPaymentApi(this.dio);

  // Fetch one admission application
  Future<dynamic> getApplication(String applicationId) async {
    try {
      final response = await dio.get(
        '/admin/admissions/applications/$applicationId',
      );
      return response.data;
    } on DioException catch (e) {
      throw Exception(
        e.response?.data?['message'] ??
            'Unable to fetch admission application',
      );
    }
  }

  // Fetch all admission applications
  Future<dynamic> getApplications({
    String? status,
    String? search,
  }) async {
    try {
      final response = await dio.get(
        '/admin/admissions/applications',
        queryParameters: {
          if (status != null && status.isNotEmpty)
            'status': status,
          if (search != null && search.isNotEmpty)
            'search': search,
        },
      );
      return response.data;
    } on DioException catch (e) {
      throw Exception(
        e.response?.data?['message'] ??
            'Unable to fetch admission applications',
      );
    }
  }

  // Enroll an approved applicant
  Future<dynamic> enrollStudent(String applicationId) async {
    try {
      final response = await dio.post(
        '/admin/admissions/applications/$applicationId/enroll',
      );
      return response.data;
    } on DioException catch (e) {
      throw Exception(
        e.response?.data?['message'] ??
            'Unable to enroll student',
      );
    }
  }

  // Generate admission fee
  Future<dynamic> generateAdmissionFee({
    required String applicationId,
    required int amount,
  }) async {
    try {
      final response = await dio.post(
        '/admin/admissions/applications/$applicationId/generate-fee',
        data: {
          'amount': amount,
        },
      );
      return response.data;
    } on DioException catch (e) {
      throw Exception(
        e.response?.data?['message'] ??
            'Unable to generate admission fee',
      );
    }
  }

  // Verify admission fee payment
  Future<dynamic> verifyAdmissionPayment(
    String applicationId,
  ) async {
    try {
      final response = await dio.patch(
        '/admin/admissions/applications/$applicationId/verify-payment',
      );
      return response.data;
    } on DioException catch (e) {
      throw Exception(
        e.response?.data?['message'] ??
            'Unable to verify admission payment',
      );
    }
  }

  // Fetch fee records
  Future<dynamic> getFees() async {
    try {
      final response = await dio.get('/admin/fees');
      return response.data;
    } on DioException catch (e) {
      throw Exception(
        e.response?.data?['message'] ??
            'Unable to fetch fees',
      );
    }
  }

  Future<dynamic> getAdmissionFee(String applicationId) async {
  try {
    final response = await dio.get(
      '/admin/admissions/applications/$applicationId/admission-fee',
    );

    return response.data;
  } on DioException catch (e) {
    throw Exception(
      e.response?.data?['message'] ??
          'Failed to retrieve admission fee',
    );
  }
}


Future<dynamic> getFeeDetails(String feeId) async {
  try {
    final response = await dio.get('/admin/fees/$feeId');
    return response.data;
  } on DioException catch (e) {
    throw Exception(
      e.response?.data?['message'] ??
          'Failed to retrieve payment history',
    );
  }
}


  // Collect admission fee using existing Fees API
  Future<dynamic> collectAdmissionFee({
    required String feeId,
    required int amount,
    required String paymentMode,
    String? note,
  }) async {
    try {
      final response = await dio.post(
        '/admin/fees/$feeId/collect',
        data: {
          'amount': amount,
          'paymentMode': paymentMode,
          'note': note,
        },
      );
      return response.data;
    } on DioException catch (e) {
      throw Exception(
        e.response?.data?['message'] ??
            'Unable to collect admission fee',
      );
    }
  }
}
