import 'dart:typed_data';
import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import 'models/admission_model.dart';

class AdmissionsRepository {
  Dio get _dio => DioClient.instance.client;

  Future<Map<String, dynamic>> list({
    String? status,
    String? courseId,
    String? search,
    int page = 1,
    int take = 20,
    String? overrideCollegeId,
  }) async {
    try {
      final res = await _dio.get('/admissions', queryParameters: {
        if (status != null && status.isNotEmpty) 'status': status,
        if (courseId != null && courseId.isNotEmpty) 'courseId': courseId,
        if (search != null && search.isNotEmpty) 'search': search,
        'page': page,
        'take': take,
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return (res.data as Map).cast<String, dynamic>();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<AdmissionStats> stats({String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/admissions/stats', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return AdmissionStats.fromJson((res.data as Map).cast<String, dynamic>());
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<AdmissionGenderStats> genderStats({String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/admissions/analytics', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return AdmissionGenderStats.fromJson((res.data as Map).cast<String, dynamic>());
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<AdmissionReport> report({
    String? academicYearId,
    String? overrideCollegeId,
  }) async {
    try {
      final res = await _dio.get('/admissions/report', queryParameters: {
        if (academicYearId != null && academicYearId.isNotEmpty)
          'academicYearId': academicYearId,
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return AdmissionReport.fromJson((res.data as Map).cast<String, dynamic>());
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<AdmissionModel> getOne(String id, {String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/admissions/$id', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return AdmissionModel.fromJson((res.data as Map).cast<String, dynamic>());
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<AdmissionModel> create(
    Map<String, dynamic> fields, {
    Uint8List? studentPhoto,
    Uint8List? tenthMarksheet,
    Uint8List? twelfthMarksheet,
    Uint8List? transferCertificate,
    String? overrideCollegeId,
  }) async {
    try {
      final fd = FormData.fromMap({
        ...fields.map((k, v) => MapEntry(k, v == null ? '' : '$v')),
        if (studentPhoto != null)
          'studentPhoto': MultipartFile.fromBytes(studentPhoto, filename: 'student_photo.png'),
        if (tenthMarksheet != null)
          'tenthMarksheet': MultipartFile.fromBytes(tenthMarksheet, filename: 'tenth.png'),
        if (twelfthMarksheet != null)
          'twelfthMarksheet': MultipartFile.fromBytes(twelfthMarksheet, filename: 'twelfth.png'),
        if (transferCertificate != null)
          'transferCertificate': MultipartFile.fromBytes(transferCertificate, filename: 'tc.png'),
      });
      final res = await _dio.post('/admissions', data: fd, queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return AdmissionModel.fromJson((res.data as Map).cast<String, dynamic>());
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<AdmissionModel> update(
    String id,
    Map<String, dynamic> fields, {
    Uint8List? studentPhoto,
    Uint8List? tenthMarksheet,
    Uint8List? twelfthMarksheet,
    Uint8List? transferCertificate,
    String? overrideCollegeId,
  }) async {
    try {
      final fd = FormData.fromMap({
        ...fields.map((k, v) => MapEntry(k, v == null ? '' : '$v')),
        if (studentPhoto != null)
          'studentPhoto': MultipartFile.fromBytes(studentPhoto, filename: 'student_photo.png'),
        if (tenthMarksheet != null)
          'tenthMarksheet': MultipartFile.fromBytes(tenthMarksheet, filename: 'tenth.png'),
        if (twelfthMarksheet != null)
          'twelfthMarksheet': MultipartFile.fromBytes(twelfthMarksheet, filename: 'twelfth.png'),
        if (transferCertificate != null)
          'transferCertificate': MultipartFile.fromBytes(transferCertificate, filename: 'tc.png'),
      });
      final res = await _dio.patch('/admissions/$id', data: fd, queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return AdmissionModel.fromJson((res.data as Map).cast<String, dynamic>());
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> setStatus(String id, String status, {String? overrideCollegeId}) async {
    try {
      await _dio.patch('/admissions/$id/status', data: {'status': status}, queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> delete(String id, {String? overrideCollegeId}) async {
    try {
      await _dio.delete('/admissions/$id', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}

final admissionsRepositoryProvider = AdmissionsRepository();