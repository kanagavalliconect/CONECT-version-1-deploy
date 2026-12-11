import 'dart:io';

import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';
import '../models/admission_document_model.dart';

class AdmissionDocumentApi {
  Dio get _dio => DioClient.instance.client;

  static const String _applicationsEndpoint =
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
      if (data['documents'] is List) return data['documents'];
    }

    return [];
  }

  Future<List<AdmissionDocumentModel>> getDocuments(
    String applicationId,
  ) async {
    try {
      final response = await _dio.get(
        '$_applicationsEndpoint/$applicationId/documents',
      );

      return _extractList(response.data)
          .whereType<Map>()
          .map(
            (item) => AdmissionDocumentModel.fromJson(
              Map<String, dynamic>.from(item),
            ),
          )
          .toList();
    } on DioException catch (error) {
      throw Exception(_message(error, 'Unable to load documents'));
    }
  }

  Future<AdmissionDocumentModel> uploadDocument({
    required String applicationId,
    required String documentType,
    required File file,
  }) async {
    try {
      final formData = FormData.fromMap({
        'documentType': documentType,
        'file': await MultipartFile.fromFile(
          file.path,
          filename: file.path.split(Platform.pathSeparator).last,
        ),
      });

      final response = await _dio.post(
        '$_applicationsEndpoint/$applicationId/documents',
        data: formData,
        options: Options(
          contentType: 'multipart/form-data',
        ),
      );

      return _parseDocument(response.data);
    } on DioException catch (error) {
      throw Exception(_message(error, 'Document upload failed'));
    }
  }

  Future<AdmissionDocumentModel> reviewDocument({
    required String documentId,
    required String status,
    String? remarks,
  }) async {
    try {
      final response = await _dio.patch(
        '$_applicationsEndpoint/documents/$documentId/review',
        data: {
          'status': status,
          'remarks': remarks,
        },
      );

      return _parseDocument(response.data);
    } on DioException catch (error) {
      throw Exception(_message(error, 'Document review failed'));
    }
  }

  Future<Response<List<int>>> downloadDocument({
    required String applicationId,
    required String documentId,
  }) async {
    try {
      return await _dio.get<List<int>>(
        '$_applicationsEndpoint/$applicationId/documents/$documentId/download',
        options: Options(
          responseType: ResponseType.bytes,
        ),
      );
    } on DioException catch (error) {
      throw Exception(_message(error, 'Document download failed'));
    }
  }

  AdmissionDocumentModel _parseDocument(dynamic response) {
    final data = _unwrap(response);

    if (data is! Map) {
      throw const FormatException('Invalid document response');
    }

    return AdmissionDocumentModel.fromJson(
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