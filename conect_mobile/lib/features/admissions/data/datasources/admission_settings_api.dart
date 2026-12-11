
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/network/dio_client.dart';
import '../models/admission_setting_model.dart';
import '../models/admission_seat_model.dart';

class AdmissionSettingsApi {
  final Dio _dio = DioClient.instance.client;

  static const String _base = '/admin/admissions';

  // Extract a list from common API response formats.
  List<dynamic> _extractList(dynamic response) {
    dynamic data = response;

    if (data is Map) {
      if (data['data'] != null) {
        data = data['data'];
      }

      if (data is Map) {
        data = data['items'] ??
            data['seats'] ??
            data['results'] ??
            data['data'] ??
            [];
      }
    }

    return data is List ? data : [];
  }

  // Extract a settings object from common API response formats.
  Map<String, dynamic>? _extractObject(dynamic response) {
    dynamic data = response;

    while (data is Map && data['data'] is Map) {
      data = data['data'];
    }

    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }

    return null;
  }

  // GET admission settings for an academic year.
  Future<AdmissionSettingModel?> getSettings(
    String academicYear,
  ) async {
    try {
      final response = await _dio.get(
        '$_base/settings',
        queryParameters: {
          'academicYear': academicYear,
        },
      );

      final data = _extractObject(response.data);

      if (data == null) return null;

      return AdmissionSettingModel.fromJson(data);
    } on DioException catch (e) {
      debugPrint('GET admission settings failed');
      debugPrint('URL: ${e.requestOptions.uri}');
      debugPrint('Status: ${e.response?.statusCode}');
      debugPrint('Response: ${e.response?.data}');
      rethrow;
    }
  }

  // CREATE OR UPDATE admission settings.
  // Backend route: POST /admin/admissions/settings
  Future<void> saveSettings({
    required String academicYear,
    required bool applicationOpen,
    DateTime? startDate,
    DateTime? endDate,
    required List<String> requiredDocuments,
    required List<String> availableClasses,
    required bool entranceTestRequired,
    required bool interviewRequired,
    required double applicationFee,
    Map<String, dynamic>? formConfiguration,
  }) async {
    try {
      await _dio.post(
        '$_base/settings',
        data: {
          'academicYear': academicYear,
          'applicationOpen': applicationOpen,
          'startDate': startDate?.toIso8601String(),
          'endDate': endDate?.toIso8601String(),
          'requiredDocuments': requiredDocuments,
          'availableClasses': availableClasses,
          'entranceTestRequired': entranceTestRequired,
          'interviewRequired': interviewRequired,
          'applicationFee': applicationFee,
          'formConfiguration': formConfiguration ?? {},
        },
      );
    } on DioException catch (e) {
      debugPrint('SAVE admission settings failed');
      debugPrint('Method: ${e.requestOptions.method}');
      debugPrint('URL: ${e.requestOptions.uri}');
      debugPrint('Status: ${e.response?.statusCode}');
      debugPrint('Response: ${e.response?.data}');
      rethrow;
    }
  }

  // GET seat capacity.
  Future<List<AdmissionSeatModel>> getSeats(
    String academicYear,
  ) async {
    try {
      final response = await _dio.get(
        '$_base/seats',
        queryParameters: {
          'academicYear': academicYear,
        },
      );

      return _extractList(response.data)
          .whereType<Map>()
          .map(
            (item) => AdmissionSeatModel.fromJson(
              Map<String, dynamic>.from(item),
            ),
          )
          .toList();
    } on DioException catch (e) {
      debugPrint('GET admission seats failed');
      debugPrint('URL: ${e.requestOptions.uri}');
      debugPrint('Status: ${e.response?.statusCode}');
      debugPrint('Response: ${e.response?.data}');
      rethrow;
    }
  }

  // CREATE seat capacity.
  Future<void> createSeat({
    required String academicYear,
    required String className,
    String? section,
    required int capacity,
    required int reservedCount,
  }) async {
    try {
      await _dio.post(
        '$_base/seats',
        data: {
          'academicYear': academicYear,
          'className': className,
          'section': section,
          'capacity': capacity,
          'reservedCount': reservedCount,
        },
      );
    } on DioException catch (e) {
      debugPrint('CREATE admission seat failed');
      debugPrint('URL: ${e.requestOptions.uri}');
      debugPrint('Status: ${e.response?.statusCode}');
      debugPrint('Response: ${e.response?.data}');
      rethrow;
    }
  }

  // UPDATE seat capacity and reserved count.
Future<void> updateSeat({
  required String seatId,
  required int capacity,
  required int reservedCount,
}) async {
  try {
    await _dio.patch(
      '$_base/seats/$seatId',
      data: {
        'capacity': capacity,
        'reservedCount': reservedCount,
      },
    );
  } on DioException catch (e) {
    debugPrint('UPDATE admission seat failed');
    debugPrint('URL: ${e.requestOptions.uri}');
    debugPrint('Status: ${e.response?.statusCode}');
    debugPrint('Response: ${e.response?.data}');
    rethrow;
  }
}

  
  // DELETE seat configuration.
  Future<void> deleteSeat(String seatId) async {
    try {
      await _dio.delete(
        '$_base/seats/$seatId',
      );
    } on DioException catch (e) {
      debugPrint('DELETE admission seat failed');
      debugPrint('URL: ${e.requestOptions.uri}');
      debugPrint('Status: ${e.response?.statusCode}');
      debugPrint('Response: ${e.response?.data}');
      rethrow;
    }
  }
}
