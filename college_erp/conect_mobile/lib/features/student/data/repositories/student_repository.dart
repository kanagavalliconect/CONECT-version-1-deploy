import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../models/student_model.dart';

class StudentRepository {
  Dio get _dio => DioClient.instance.client;

  // ─── STUDENT LIST ───
  Future<StudentPaginatedResult> listStudents({
    String? status,
    String? department,
    String? course,
    int? semester,
    String? search,
    String? overrideCollegeId,
    int page = 1,
    int take = 20,
  }) async {
    try {
      final res = await _dio.get('/students', queryParameters: {
        if (status != null) 'status': status,
        if (department != null) 'department': department,
        if (course != null) 'course': course,
        if (semester != null) 'semester': semester,
        if (search != null) 'search': search,
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
        'page': page,
        'take': take,
      });
      final data = res.data as Map<String, dynamic>;
      final raw = (data['data'] as List?) ?? [];
      final meta = data['meta'] as Map<String, dynamic>?;
      return StudentPaginatedResult(
        students: raw
            .map((e) => StudentModel.fromJson(e as Map<String, dynamic>))
            .toList(),
        total: meta?['total'] ?? 0,
        page: meta?['page'] ?? 1,
        take: meta?['take'] ?? 20,
        totalPages: meta?['totalPages'] ?? 0,
        hasNext: meta?['hasNext'] ?? false,
        hasPrev: meta?['hasPrev'] ?? false,
      );
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<StudentModel> getStudent(String id, {String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/students/$id', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return StudentModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<StudentModel> createStudent(Map<String, dynamic> body,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.post('/students', data: body, queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return StudentModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<StudentModel> updateStudent(String id, Map<String, dynamic> body,
      {String? overrideCollegeId}) async {
    try {
      final res = await _dio.patch('/students/$id', data: body, queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return StudentModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> deleteStudent(String id, {String? overrideCollegeId}) async {
    try {
      await _dio.delete('/students/$id', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ─── LOGIN / CREDENTIALS ───
  Future<Map<String, dynamic>> createStudentLogin(
    String id, {
    required String email,
    required String password,
    String? overrideCollegeId,
  }) async {
    try {
      final res = await _dio.post(
        '/students/$id/create-login',
        data: {'email': email, 'password': password},
        queryParameters: {
          if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
        },
      );
      return res.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Map<String, dynamic>> createParentLogin(
    String id, {
    required String email,
    required String password,
    String? overrideCollegeId,
  }) async {
    try {
      final res = await _dio.post(
        '/students/$id/parent-login',
        data: {'email': email, 'password': password},
        queryParameters: {
          if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
        },
      );
      return res.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<Map<String, dynamic>> linkParentToStudent(
    String studentId, {
    required String parentEmail,
    required String parentPassword,
    String? relation,
    String? overrideCollegeId,
  }) async {
    try {
      final res = await _dio.post(
        '/me/parent/link-child',
        data: {
          'studentId': studentId,
          'parentEmail': parentEmail,
          'parentPassword': parentPassword,
          if (relation != null) 'relation': relation,
        },
        queryParameters: {
          if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
        },
      );
      return res.data as Map<String, dynamic>;
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> resetStudentPassword(
    String id, {
    required String password,
    String? overrideCollegeId,
  }) async {
    try {
      await _dio.post(
        '/students/$id/reset-password',
        data: {'password': password},
        queryParameters: {
          if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
        },
      );
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ─── ENROLLMENT ───
  Future<List<EnrollmentModel>> listEnrollments(
    String id, {
    String? overrideCollegeId,
  }) async {
    try {
      final res = await _dio.get('/students/$id/enrollments', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      final list = (res.data as List?) ?? [];
      return list
          .map((e) => EnrollmentModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<EnrollmentModel> enrollStudent(
    String id, {
    required String academicYear,
    String? courseId,
    String? semesterId,
    String? overrideCollegeId,
  }) async {
    try {
      final res = await _dio.post(
        '/students/$id/enrollments',
        data: {
          'academicYear': academicYear,
          if (courseId != null) 'courseId': courseId,
          if (semesterId != null) 'semesterId': semesterId,
        },
        queryParameters: {
          if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
        },
      );
      return EnrollmentModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> removeEnrollment(
    String id,
    String enrollmentId, {
    String? overrideCollegeId,
  }) async {
    try {
      await _dio.delete(
        '/students/$id/enrollments/$enrollmentId',
        queryParameters: {
          if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
        },
      );
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // ─── STATS ───
  Future<StudentStatsModel> getStats({String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/students/stats', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return StudentStatsModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}

class StudentStatsModel {
  final int total;
  final int active;
  final int onLeave;
  final int suspended;
  final int graduated;
  final int droppedOut;
  final int terminated;

  StudentStatsModel({
    required this.total,
    required this.active,
    required this.onLeave,
    required this.suspended,
    required this.graduated,
    required this.droppedOut,
    required this.terminated,
  });

  factory StudentStatsModel.fromJson(Map<String, dynamic> json) =>
      StudentStatsModel(
        total: (json['total'] as num?)?.toInt() ?? 0,
        active: (json['active'] as num?)?.toInt() ?? 0,
        onLeave: (json['onLeave'] as num?)?.toInt() ?? 0,
        suspended: (json['suspended'] as num?)?.toInt() ?? 0,
        graduated: (json['graduated'] as num?)?.toInt() ?? 0,
        droppedOut: (json['droppedOut'] as num?)?.toInt() ?? 0,
      terminated: (json['terminated'] as num?)?.toInt() ?? 0,
      );
}

class StudentPaginatedResult {
  final List<StudentModel> students;
  final int total;
  final int page;
  final int take;
  final int totalPages;
  final bool hasNext;
  final bool hasPrev;

  const StudentPaginatedResult({
    required this.students,
    required this.total,
    required this.page,
    required this.take,
    required this.totalPages,
    required this.hasNext,
    required this.hasPrev,
  });
}

