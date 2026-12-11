import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../models/teacher_model.dart';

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
        if (qualification != null && qualification.isNotEmpty)
          'qualification': qualification,
        if (specialization != null && specialization.isNotEmpty)
          'specialization': specialization,
        if (joiningDate != null && joiningDate.isNotEmpty)
          'joiningDate': joiningDate,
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
    String? email,
    String? phone,
    String? employeeNo,
    String? qualification,
    String? specialization,
    String? joiningDate,
    List<String>? subjects,
    List<String>? classRoomIds,
    String? status,
  }) async {
    try {
      await _dio.put('/admin/teachers/$id', data: {
        if (name != null && name.isNotEmpty) 'name': name,
        if (email != null) 'email': email.trim().toLowerCase(),
        if (phone != null) 'phone': phone,
        if (employeeNo != null) 'employeeNo': employeeNo,
        if (qualification != null) 'qualification': qualification,
        if (specialization != null) 'specialization': specialization,
        if (joiningDate != null) 'joiningDate': joiningDate,
        if (subjects != null) 'subjects': subjects,
        if (classRoomIds != null) 'classRoomIds': classRoomIds,
        if (status != null) 'status': status,
      });
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<String> resetPassword(String id, String newPassword) async {
    try {
      final res = await _dio.post('/admin/teachers/$id/password-reset',
          data: {'newPassword': newPassword});
      return (res.data as Map?)?['message']?.toString() ??
          'Teacher password has been reset';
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

  Future<Map<String, dynamic>> replaceTeacher(
    String oldTeacherProfileId,
    String newTeacherProfileId,
  ) async {
    try {
      final res = await _dio.post(
        '/admin/teachers/$oldTeacherProfileId/replace',
        data: {'newTeacherProfileId': newTeacherProfileId},
      );
      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<Map<String, dynamic>>> transferHistory() async {
    try {
      final res = await _dio.get('/admin/teachers/transfers');
      return ((res.data as List?) ?? [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<TeacherPerformanceModel> performance(String id) async {
    try {
      final res = await _dio.get('/admin/teachers/$id/performance');
      return TeacherPerformanceModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}
