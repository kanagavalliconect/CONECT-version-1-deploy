
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_client.dart';

class StudentAdmissionProvider {
  final Dio dio;

  StudentAdmissionProvider(this.dio);

  Future<Map<String, dynamic>> getMyAdmission() async {
    try {
      final response = await dio.get('/student/admissions/me');

      if (response.data is Map) {
        return Map<String, dynamic>.from(response.data as Map);
      }

      throw Exception('Invalid admission response from server.');
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }
}

final studentAdmissionProvider =
    FutureProvider<Map<String, dynamic>>((ref) async {
  final dio = DioClient.instance.client;

  final provider = StudentAdmissionProvider(dio);

  return provider.getMyAdmission();
});
