import 'dart:typed_data';
import 'package:dio/dio.dart';
import '../../../../../core/network/dio_client.dart';

class StaffBulkRepository {
  Dio get _dio => DioClient.instance.client;

  Future<Map<String, dynamic>> importCsv({
    required Uint8List bytes,
    required String filename,
    String? departmentId,
    String duplicateStrategy = 'SKIP',
    bool dryRun = true,
    String? overrideCollegeId,
  }) async {
    try {
      final form = FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: filename),
        if (departmentId != null) 'departmentId': departmentId,
        'duplicateStrategy': duplicateStrategy,
        'dryRun': dryRun.toString(),
      });
      final res = await _dio.post('/staff/bulk-import', data: form,
          queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return (res.data as Map).cast<String, dynamic>();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}

final staffBulkRepositoryProvider = StaffBulkRepository();

const kStaffImportTemplateCsv =
    'employeeId,name,email,phone,role,department,designation,employmentType,status,dateOfJoining,salary,address,qualifications,experienceYears,emergencyContact\n'
    'EMP001,John Doe,john@example.com,9000000001,LECTURER,__DEPARTMENT__,Assistant Professor,PERMANENT,ACTIVE,2024-06-01,50000,Chennai,MCA,5,9000000002\n';

/// Builds the staff import template, injecting the selected department name
/// (blank when none is chosen) so the downloaded file matches the UI selection.
String buildStaffTemplateCsv(String? department) =>
    kStaffImportTemplateCsv.replaceAll('__DEPARTMENT__', department ?? '');