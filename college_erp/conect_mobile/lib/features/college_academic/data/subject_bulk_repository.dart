import 'dart:typed_data';
import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';

class SubjectBulkRepository {
  Dio get _dio => DioClient.instance.client;

  Future<Map<String, dynamic>> importCsv({
    required Uint8List bytes,
    required String filename,
    String duplicateStrategy = 'SKIP',
    bool dryRun = true,
    String? overrideCollegeId,
  }) async {
    try {
      final form = FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: filename),
        'duplicateStrategy': duplicateStrategy,
        'dryRun': dryRun.toString(),
      });
      final res = await _dio.post('/subjects/bulk-import', data: form,
          queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return (res.data as Map).cast<String, dynamic>();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}

final subjectBulkRepositoryProvider = SubjectBulkRepository();

const kSubjectImportTemplateCsv =
    'name,code,type,credits,is_active\n'
    'Programming in C,CS101,CORE,4,true\n'
    'Data Structures,CS102,CORE,4,true\n'
    'English Communication,EN101,LANGUAGE,3,true\n';