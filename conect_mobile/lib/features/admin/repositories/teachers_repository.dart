import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../data/models/teacher_model.dart';

class TeachersRepository {
  Dio get _dio => DioClient.instance.client;

  Future<List<TeacherModel>> list({String? search}) async {
    try {
      final res = await _dio.get(
        '/admin/teachers',
        queryParameters: {
          if (search != null && search.isNotEmpty) 'search': search,
        },
      );
      final raw = (res.data as List?) ?? [];
      return raw
          .map((e) => TeacherModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<TeacherModel> detail(String id) async {
    try {
      final res = await _dio.get('/admin/teachers/$id');
      return TeacherModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<String> create({
    required String name,
    required String email,
    required String employeeNo,
    String? password,
    String? qualification,
    String? specialization,
    String? joiningDate,
    List<String>? subjects,
    List<String>? classRoomIds,
  }) async {
    try {
      final res = await _dio.post('/admin/teachers', data: {
        'name': name,
        'email': email,
        'employeeNo': employeeNo,
        if (password != null && password.isNotEmpty) 'password': password,
        if (qualification != null) 'qualification': qualification,
        if (specialization != null) 'specialization': specialization,
        if (joiningDate != null) 'joiningDate': joiningDate,
        if (subjects != null) 'subjects': subjects,
        if (classRoomIds != null) 'classRoomIds': classRoomIds,
      });
      return (res.data as Map)['id']?.toString() ?? '';
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> update(
    String id, {
    String? name,
    String? qualification,
    String? specialization,
    List<String>? subjects,
    List<String>? classRoomIds,
    String? status,
  }) async {
    try {
      await _dio.put('/admin/teachers/$id', data: {
        if (name != null) 'name': name,
        if (qualification != null) 'qualification': qualification,
        if (specialization != null) 'specialization': specialization,
        if (subjects != null) 'subjects': subjects,
        if (classRoomIds != null) 'classRoomIds': classRoomIds,
        if (status != null) 'status': status,
      });
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> archive(String id) async {
    try {
      await _dio.delete('/admin/teachers/$id');
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<TeacherPerformanceModel> performance(String id) async {
    try {
      final res = await _dio.get('/admin/teachers/$id/performance');
      return TeacherPerformanceModel.fromJson(
        res.data as Map<String, dynamic>,
      );
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}
