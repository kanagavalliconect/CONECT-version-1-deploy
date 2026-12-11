import 'dart:typed_data';
import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';

class StudentBulkRepository {
  Dio get _dio => DioClient.instance.client;

  Future<Map<String, dynamic>> importCsv({
    required Uint8List bytes,
    required String filename,
    required String departmentId,
    required String courseId,
    required String academicYearId,
    required String semesterId,
    required int yearOfStudy,
    String duplicateStrategy = 'SKIP',
    bool dryRun = true,
    String? overrideCollegeId,
  }) async {
    try {
      final form = FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: filename),
        'departmentId': departmentId,
        'courseId': courseId,
        'academicYearId': academicYearId,
        'semesterId': semesterId,
        'yearOfStudy': yearOfStudy.toString(),
        'duplicateStrategy': duplicateStrategy,
        'dryRun': dryRun.toString(),
      });
      final res = await _dio.post('/students/bulk-import', data: form,
          queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return (res.data as Map).cast<String, dynamic>();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}

final studentBulkRepositoryProvider = StudentBulkRepository();

const kStudentImportTemplateCsv =
    'studentId,admissionNo,name,email,phone,gender,dateOfBirth,rollNumber,admissionDate,parentName,parentPhone,address,status\n'
    'STU001,ADM001,John Doe,john@example.com,9000000001,MALE,2005-01-15,R1,2026-06-01,Jane Doe,9000000002,City,ACTIVE\n';