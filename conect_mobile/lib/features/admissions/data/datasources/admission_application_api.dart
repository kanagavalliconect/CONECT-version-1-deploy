import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';
import '../models/admission_application_model.dart';

class AdmissionApplicationApi {
  Dio get _dio => DioClient.instance.client;

  static const String _endpoint =
      '/admin/admissions/applications';

  dynamic _unwrap(dynamic response) {
    if (response is Map && response['data'] != null) {
      return response['data'];
    }

    return response;
  }

  List<dynamic> _extractList(dynamic response) {
    final data = _unwrap(response);

    if (data is List) return data;

    if (data is Map) {
      if (data['items'] is List) return data['items'];
      if (data['applications'] is List) {
        return data['applications'];
      }
    }

    return [];
  }

  Future<List<AdmissionApplicationModel>> getApplications({
    String? search,
    String? status,
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final response = await _dio.get(
        _endpoint,
        queryParameters: {
          'page': page,
          'limit': limit,
          if (search != null && search.trim().isNotEmpty)
            'search': search.trim(),
          if (status != null && status != 'ALL')
            'status': status,
        },
      );

      return _extractList(response.data)
          .whereType<Map>()
          .map(
            (item) => AdmissionApplicationModel.fromJson(
              Map<String, dynamic>.from(item),
            ),
          )
          .toList();
    } on DioException catch (error) {
      throw Exception(_message(error, 'Unable to load applications'));
    }
  }

  Future<AdmissionApplicationModel> getApplication(
    String id,
  ) async {
    try {
      final response = await _dio.get('$_endpoint/$id');
      final data = _unwrap(response.data);

      if (data is! Map) {
        throw const FormatException(
          'Invalid application response',
        );
      }

      return AdmissionApplicationModel.fromJson(
        Map<String, dynamic>.from(data),
      );
    } on DioException catch (error) {
      throw Exception(_message(error, 'Unable to load application'));
    }
  }

  Future<AdmissionApplicationModel> createDraft(
    Map<String, dynamic> payload,
  ) async {
    try {
      final response = await _dio.post(
        _endpoint,
        data: payload,
      );

      return _parseApplication(response.data);
    } on DioException catch (error) {
      throw Exception(_message(error, 'Unable to save application'));
    }
  }

  Future<AdmissionApplicationModel> updateDraft(
    String id,
    Map<String, dynamic> payload,
  ) async {
    try {
      final response = await _dio.patch(
        '$_endpoint/$id',
        data: payload,
      );

      return _parseApplication(response.data);
    } on DioException catch (error) {
      throw Exception(_message(error, 'Unable to update application'));
    }
  }

  Future<AdmissionApplicationModel> submitApplication(
    String id,
  ) async {
    try {
      final response = await _dio.post(
        '$_endpoint/$id/submit',
      );

      return _parseApplication(response.data);
    } on DioException catch (error) {
      throw Exception(_message(error, 'Unable to submit application'));
    }
  }

  AdmissionApplicationModel _parseApplication(dynamic response) {
    final data = _unwrap(response);

    if (data is! Map) {
      throw const FormatException(
        'Invalid application response',
      );
    }

    return AdmissionApplicationModel.fromJson(
      Map<String, dynamic>.from(data),
    );
  }

  String _message(DioException error, String fallback) {
    final data = error.response?.data;

    if (data is Map && data['message'] != null) {
      final message = data['message'];

      if (message is List) return message.join(', ');
      return message.toString();
    }

    return error.message ?? fallback;
  }
}