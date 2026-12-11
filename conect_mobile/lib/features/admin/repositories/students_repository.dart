import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../data/models/class_room_model.dart';
import '../data/models/student_model.dart';

class StudentsRepository {
  Dio get _dio => DioClient.instance.client;

  Future<StudentListPageResult> list({
    String? search,
    String? classRoomId,
    String? status,
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final res = await _dio.get(
        '/admin/students',
        queryParameters: {
          if (search != null && search.isNotEmpty) 'search': search,
          if (classRoomId != null && classRoomId.isNotEmpty)
            'classRoomId': classRoomId,
          if (status != null && status.isNotEmpty) 'status': status,
          'page': page,
          'limit': limit,
        },
      );
      return StudentListPageResult.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<StudentModel> detail(String id) async {
    try {
      final res = await _dio.get('/admin/students/$id');
      return StudentModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<String> create({
    required String name,
    required String email,
    required String admissionNo,
    String? password,
    String? rollNo,
    String? classRoomId,
    String? dob,
    String? gender,
    String? bloodGroup,
    String? address,
    String? guardianName,
    String? guardianPhone,
    String? guardianEmail,
  }) async {
    try {
      final res = await _dio.post('/admin/students', data: {
        'name': name,
        'email': email,
        'admissionNo': admissionNo,
        if (password != null && password.isNotEmpty) 'password': password,
        if (rollNo != null) 'rollNo': rollNo,
        if (classRoomId != null) 'classRoomId': classRoomId,
        if (dob != null) 'dob': dob,
        if (gender != null) 'gender': gender,
        if (bloodGroup != null) 'bloodGroup': bloodGroup,
        if (address != null) 'address': address,
        if (guardianName != null) 'guardianName': guardianName,
        if (guardianPhone != null) 'guardianPhone': guardianPhone,
        if (guardianEmail != null) 'guardianEmail': guardianEmail,
      });
      return (res.data as Map)['id']?.toString() ?? '';
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> update(
    String id, {
    String? name,
    String? avatarUrl,
    String? admissionNo,
    String? rollNo,
    String? classRoomId,
    String? dob,
    String? gender,
    String? bloodGroup,
    String? address,
    String? guardianName,
    String? guardianPhone,
    String? guardianEmail,
    String? status,
  }) async {
    try {
      await _dio.put('/admin/students/$id', data: {
        if (name != null) 'name': name,
        if (avatarUrl != null) 'avatarUrl': avatarUrl,
        if (admissionNo != null) 'admissionNo': admissionNo,
        if (rollNo != null) 'rollNo': rollNo,
        if (classRoomId != null) 'classRoomId': classRoomId,
        if (dob != null) 'dob': dob,
        if (gender != null) 'gender': gender,
        if (bloodGroup != null) 'bloodGroup': bloodGroup,
        if (address != null) 'address': address,
        if (guardianName != null) 'guardianName': guardianName,
        if (guardianPhone != null) 'guardianPhone': guardianPhone,
        if (guardianEmail != null) 'guardianEmail': guardianEmail,
        if (status != null) 'status': status,
      });
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> archive(String id) async {
    try {
      await _dio.delete('/admin/students/$id');
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<ClassRoomModel>> classes() async {
    try {
      final res = await _dio.get('/admin/students/classes');
      final raw = (res.data as List?) ?? [];
      return raw
          .map((e) => ClassRoomModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}
