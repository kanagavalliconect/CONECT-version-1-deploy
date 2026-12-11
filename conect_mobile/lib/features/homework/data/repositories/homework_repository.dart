import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';
import '../models/homework_models.dart';
import '../../../admin/data/models/timetable_model.dart';

class HomeworkRepository {
  final Dio _dio = DioClient.instance.client;

  // Extract a list from either a direct response or { data: [...] }.
  List<dynamic> _extractList(dynamic responseData) {
    if (responseData is List) {
      return responseData;
    }

    if (responseData is Map) {
      final data = responseData['data'];

      if (data is List) {
        return data;
      }

      if (data is Map && data['data'] is List) {
        return data['data'] as List;
      }
    }

    return [];
  }

  // Extract an object from either a direct response or { data: {...} }.
  Map<String, dynamic> _extractObject(dynamic responseData) {
    if (responseData is Map) {
      final data = responseData['data'];

      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }

      return Map<String, dynamic>.from(responseData);
    }

    throw const FormatException('Invalid API response format');
  }

  // Log Dio errors without exposing authorization headers or tokens.
  void _handleDioError(String operation, DioException error) {
    print('========== $operation ERROR ==========');
    print('Request URL: ${error.requestOptions.uri}');
    print('HTTP Method: ${error.requestOptions.method}');
    print('Status Code: ${error.response?.statusCode}');
    print('Server Response: ${error.response?.data}');
    print('Dio Message: ${error.message}');
    print('======================================');
  }

  // ADMIN: Get all homework assignments for the logged-in school.
Future<List<HomeworkAssignment>> getAdminAssignments() async {
  try {
    final response = await _dio.get('/admin/homework');

    return _extractList(response.data)
        .map(
          (item) => HomeworkAssignment.fromJson(
            Map<String, dynamic>.from(item as Map),
          ),
        )
        .toList();
  } on DioException catch (error) {
    _handleDioError('GET ADMIN HOMEWORK', error);
    rethrow;
  }
}

// ADMIN: Get submissions for an assignment.
Future<List<HomeworkSubmission>> getAdminSubmissions(
  String assignmentId,
) async {
  try {
    final response = await _dio.get(
      '/admin/homework/$assignmentId/submissions',
    );

    return _extractList(response.data)
        .map(
          (item) => HomeworkSubmission.fromJson(
            Map<String, dynamic>.from(item as Map),
          ),
        )
        .toList();
  } on DioException catch (error) {
    _handleDioError('GET ADMIN HOMEWORK SUBMISSIONS', error);
    rethrow;
  }
}

// ADMIN: Review a student submission.
Future<void> adminReviewSubmission(
  String submissionId, {
  required double marks,
  String? feedback,
}) async {
  try {
    await _dio.patch(
      '/admin/homework/submissions/$submissionId/review',
      data: {
        'marks': marks,
        'feedback': feedback,
      },
    );
  } on DioException catch (error) {
    _handleDioError('ADMIN REVIEW HOMEWORK SUBMISSION', error);
    rethrow;
  }
}


Future<List<TimetableModel>> getTeacherTimetable({
  int? dayOfWeek,
}) async {
  try {
    final response = await _dio.get(
      '/teacher/timetable',
      queryParameters: {
        if (dayOfWeek != null) 'dayOfWeek': dayOfWeek,
      },
    );

    final data = _extractList(response.data);

    return data
        .map(
          (item) => TimetableModel.fromJson(
            Map<String, dynamic>.from(item as Map),
          ),
        )
        .toList();
  } on DioException catch (error) {
    _handleDioError('GET TEACHER TIMETABLE', error);
    rethrow;
  }
}


Future<Map<String, dynamic>> getTeacherSubjectDetails() async {
  try {
    final response = await _dio.get('/teacher/subjects');
    return _extractObject(response.data);
  } on DioException catch (error) {
    _handleDioError('GET TEACHER SUBJECT DETAILS', error);
    rethrow;
  }
}


  // TEACHER: Get assigned homework
  Future<List<HomeworkAssignment>> getAssignments({
    String? classRoomId,
  }) async {
    try {
      final response = await _dio.get('/teacher/homework');

      print('HOMEWORK API URL: ${response.realUri}');
      print('HOMEWORK RESPONSE: ${response.data}');

      var assignments = _extractList(response.data)
          .map(
            (item) => HomeworkAssignment.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList();

      if (classRoomId != null && classRoomId.isNotEmpty) {
        assignments = assignments
            .where((item) => item.classRoomId == classRoomId)
            .toList();
      }

      return assignments;
    } on DioException catch (error) {
      _handleDioError('GET TEACHER HOMEWORK', error);
      rethrow;
    }
  }

  // TEACHER: Create homework
  Future<HomeworkAssignment> createAssignment(
    Map<String, dynamic> data,
  ) async {
    try {
      final response = await _dio.post(
        '/teacher/homework',
        data: data,
      );

      return HomeworkAssignment.fromJson(
        _extractObject(response.data),
      );
    } on DioException catch (error) {
      _handleDioError('CREATE TEACHER HOMEWORK', error);
      rethrow;
    }
  }

  // TEACHER: Update homework
  Future<void> updateAssignment(
    String id,
    Map<String, dynamic> data,
  ) async {
    try {
      await _dio.patch(
        '/teacher/homework/$id',
        data: data,
      );
    } on DioException catch (error) {
      _handleDioError('UPDATE TEACHER HOMEWORK', error);
      rethrow;
    }
  }

  // TEACHER: Delete homework
  Future<void> deleteAssignment(String id) async {
    try {
      await _dio.delete('/teacher/homework/$id');
    } on DioException catch (error) {
      _handleDioError('DELETE TEACHER HOMEWORK', error);
      rethrow;
    }
  }

  // TEACHER: View homework submissions
  Future<List<HomeworkSubmission>> getSubmissions(
    String assignmentId,
  ) async {
    try {
      final response = await _dio.get(
        '/teacher/homework/$assignmentId/submissions',
      );

      final data = _extractList(response.data);

      return data
          .map(
            (item) => HomeworkSubmission.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList();
    } on DioException catch (error) {
      _handleDioError('GET HOMEWORK SUBMISSIONS', error);
      rethrow;
    }
  }

  // STUDENT: Submit homework
  // Existing student API remains unchanged.
  Future<void> submitHomework(
    String assignmentId, {
    String? answer,
    String? attachmentUrl,
    String? attachmentName,
  }) async {
    try {
      await _dio.post(
        '/homework/assignments/$assignmentId/submissions',
        data: {
          'answer': answer,
          'attachmentUrl': attachmentUrl,
          'attachmentName': attachmentName,
        },
      );
    } on DioException catch (error) {
      _handleDioError('STUDENT HOMEWORK SUBMISSION', error);
      rethrow;
    }
  }

  // TEACHER: Review submission
  Future<void> reviewSubmission(
    String submissionId, {
    required double marks,
    String? feedback,
  }) async {
    try {
      await _dio.patch(
        '/teacher/submissions/$submissionId/review',
        data: {
          'marks': marks,
          'feedback': feedback,
        },
      );
    } on DioException catch (error) {
      _handleDioError('REVIEW HOMEWORK SUBMISSION', error);
      rethrow;
    }
  }

  // ADMIN: Homework dashboard
  // Existing Admin API remains unchanged.
  Future<HomeworkOverview> getOverview() async {
    try {
      final response = await _dio.get(
        '/homework/admin/overview',
      );

      return HomeworkOverview.fromJson(
        _extractObject(response.data),
      );
    } on DioException catch (error) {
      _handleDioError('ADMIN HOMEWORK OVERVIEW', error);
      rethrow;
    }
  }

  // TEACHER: Get assigned classes for dropdown
  Future<List<Map<String, dynamic>>> getTeacherClasses() async {
    try {
      final response = await _dio.get('/teacher/classes');

      return _extractList(response.data)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
    } on DioException catch (error) {
      _handleDioError('GET TEACHER CLASSES', error);
      rethrow;
    }
  }

  // TEACHER: Get assigned subjects for dropdown
  Future<List<String>> getTeacherSubjects() async {
    try {
      final response = await _dio.get('/teacher/subjects');
      final data = _extractObject(response.data);
      final subjects = data['subjects'];

      if (subjects is! List) return [];

      return subjects.map((item) => item.toString()).toList();
    } on DioException catch (error) {
      _handleDioError('GET TEACHER SUBJECTS', error);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> getTeacherClassStudents(
    String classRoomId,
  ) async {
    try {
      final response = await _dio.get(
        '/teacher/classes/$classRoomId/students',
      );

      return _extractObject(response.data);
    } on DioException catch (error) {
      _handleDioError('GET TEACHER CLASS STUDENTS', error);
      rethrow;
    }
  }

  // PARENT: Child's homework
  // Existing Parent API remains unchanged.
  Future<List<HomeworkAssignment>> getChildHomework() async {
    try {
      final response = await _dio.get('/homework/parent');

      return _extractList(response.data)
          .map(
            (item) => HomeworkAssignment.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList();
    } on DioException catch (error) {
      _handleDioError('PARENT HOMEWORK', error);
      rethrow;
    }
  }
}
