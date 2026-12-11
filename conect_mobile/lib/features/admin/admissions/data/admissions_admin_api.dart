import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';

class AdmissionsAdminApi {
  Dio get _dio => DioClient.instance.client;

  Future<dynamic> _get(String path, {Map<String, dynamic>? query}) async {
    try {
      return (await _dio.get(path, queryParameters: query)).data;
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  Future<dynamic> _send(String method, String path, {Object? data}) async {
    try {
      final response = switch (method) {
        'POST' => await _dio.post(path, data: data),
        'PATCH' => await _dio.patch(path, data: data),
        'DELETE' => await _dio.delete(path, data: data),
        _ => throw ArgumentError.value(method, 'method'),
      };
      return response.data;
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  Future<dynamic> applications({
    String? search,
    String? status,
    int page = 1,
    int limit = 20,
  }) =>
      _get(
        '/admin/admissions/applications',
        query: {
          'page': page,
          'limit': limit,
          if (search?.trim().isNotEmpty == true) 'search': search!.trim(),
          if (status != null && status != 'ALL') 'status': status,
        },
      );

  Future<dynamic> enquiries({String? search, String? status}) => _get(
        '/admin/admissions/enquiries',
        query: {
          'page': 1,
          'limit': 100,
          if (search?.trim().isNotEmpty == true) 'search': search!.trim(),
          if (status != null && status != 'ALL') 'status': status,
        },
      );

  Future<dynamic> section(String name) async {
    if (name == 'enquiries') return enquiries();
    if (name == 'applications') return applications();
    if (name == 'settings') return _get('/admin/admissions/settings');
    if (name == 'seats') return _get('/admin/admissions/seats');
    if (name == 'reports')
      return _get('/admin/reports/v3/admission-statistics');

    final applicationsResponse = await applications(page: 1, limit: 100);
    final apps = records(applicationsResponse,
        keys: const ['items', 'applications', 'data']);
    final pagination =
        applicationsResponse is Map ? applicationsResponse['pagination'] : null;
    final totalPages = pagination is Map
        ? int.tryParse('${pagination['totalPages']}') ?? 1
        : 1;
    for (var page = 2; page <= totalPages; page++) {
      final pageResponse = await applications(page: page, limit: 100);
      apps.addAll(
          records(pageResponse, keys: const ['items', 'applications', 'data']));
    }
    final endpoint = switch (name) {
      'documents' => 'documents',
      'assignments' => 'assignments',
      'evaluations' => 'evaluations',
      'interviews' => 'interviews',
      _ => throw ArgumentError.value(name, 'name'),
    };
    final results = <Map<String, dynamic>>[];
    const batchSize = 10;
    for (var start = 0; start < apps.length; start += batchSize) {
      final batch = apps.skip(start).take(batchSize);
      results.addAll(await Future.wait(batch.map((application) async {
        final id = application['id']?.toString();
        if (id == null || id.isEmpty) {
          return <String, dynamic>{
            'application': application,
            'items': <dynamic>[]
          };
        }
        final data = await _get('/admin/admissions/applications/$id/$endpoint');
        return <String, dynamic>{
          'application': application,
          'items': records(data, keys: const ['items', 'data', 'results']),
        };
      })));
    }
    return results;
  }

  Future<dynamic> teachers() => _get('/admin/teachers');
  Future<dynamic> applicationAssignments(String applicationId) =>
      _get('/admin/admissions/applications/$applicationId/assignments');
  Future<dynamic> createEnquiry(Map<String, dynamic> data) =>
      _send('POST', '/admin/admissions/enquiries', data: data);
  Future<dynamic> createApplication(Map<String, dynamic> data) =>
      _send('POST', '/admin/admissions/applications', data: data);
  Future<dynamic> updateEnquiry(String id, Map<String, dynamic> data) =>
      _send('PATCH', '/admin/admissions/enquiries/$id', data: data);
  Future<dynamic> convertEnquiry(String id) =>
      _send('POST', '/admin/admissions/enquiries/$id/convert');
  Future<dynamic> updateApplicationStatus(
          String id, Map<String, dynamic> data) =>
      _send('PATCH', '/admin/admissions/applications/$id/status', data: data);
  Future<dynamic> reviewDocument(
    String documentId,
    Map<String, dynamic> data,
  ) =>
      _send('PATCH',
          '/admin/admissions/applications/documents/$documentId/review',
          data: data);
  Future<Uint8List> downloadDocument(
    String applicationId,
    String documentId,
  ) async {
    try {
      final response = await _dio.get<List<int>>(
        '/admin/admissions/applications/$applicationId/documents/$documentId/download',
        options: Options(responseType: ResponseType.bytes),
      );
      final bytes = response.data;
      if (bytes == null || bytes.isEmpty) {
        throw Exception('The document file is empty.');
      }
      return Uint8List.fromList(bytes);
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  Future<dynamic> assignTeacher(
          String applicationId, Map<String, dynamic> data) =>
      _send('POST',
          '/admin/admissions/applications/$applicationId/assign-teacher',
          data: data);
  Future<dynamic> createEvaluation(
          String applicationId, Map<String, dynamic> data) =>
      _send('POST', '/admin/admissions/applications/$applicationId/evaluations',
          data: data);
  Future<dynamic> scheduleInterview(
          String applicationId, Map<String, dynamic> data) =>
      _send('POST', '/admin/admissions/applications/$applicationId/interviews',
          data: data);
  Future<dynamic> updateInterview(String applicationId, String interviewId,
          Map<String, dynamic> data) =>
      _send('PATCH',
          '/admin/admissions/applications/$applicationId/interviews/$interviewId',
          data: data);
  Future<dynamic> saveSettings(Map<String, dynamic> data) =>
      _send('POST', '/admin/admissions/settings', data: data);
  Future<dynamic> saveSeat(Map<String, dynamic> data) =>
      _send('POST', '/admin/admissions/seats', data: data);
  Future<dynamic> updateSeat(String id, Map<String, dynamic> data) =>
      _send('PATCH', '/admin/admissions/seats/$id', data: data);
  Future<dynamic> deleteSeat(String id) =>
      _send('DELETE', '/admin/admissions/seats/$id');

  static List<Map<String, dynamic>> records(dynamic value,
      {List<String> keys = const []}) {
    if (value is List) {
      return value
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    }
    if (value is Map) {
      final map = Map<String, dynamic>.from(value);
      for (final key in keys) {
        if (map[key] is List) return records(map[key]);
      }
    }
    return [];
  }
}
