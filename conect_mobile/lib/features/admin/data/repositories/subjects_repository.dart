
import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';
import '../models/subject_model.dart';

class SubjectsRepository {
  Dio get _dio => DioClient.instance.client;

  Future<List<SubjectModel>> list({String? search}) async {
    try {
      final response = await _dio.get(
        '/admin/subjects',
        queryParameters: {
          if (search != null && search.trim().isNotEmpty)
            'search': search.trim(),
        },
      );

      final raw = (response.data as List?) ?? [];

      return raw
          .map(
            (item) => SubjectModel.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<SubjectModel> create({
    required String name,
    String? code,
    String? description,
  }) async {
    try {
      final response = await _dio.post(
        '/admin/subjects',
        data: {
          'name': name.trim(),
          if (code != null && code.trim().isNotEmpty)
            'code': code.trim(),
          if (description != null && description.trim().isNotEmpty)
            'description': description.trim(),
        },
      );

      return SubjectModel.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<SubjectModel> update(
    String subjectId, {
    String? name,
    String? code,
    String? description,
    bool? isActive,
  }) async {
    try {
      final response = await _dio.patch(
        '/admin/subjects/$subjectId',
        data: {
          if (name != null) 'name': name.trim(),
          if (code != null) 'code': code.trim(),
          if (description != null)
            'description': description.trim(),
          if (isActive != null) 'isActive': isActive,
        },
      );

      return SubjectModel.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<ClassSubjectModel>> getClassSubjects(
    String classRoomId,
  ) async {
    try {
      final response = await _dio.get(
        '/admin/classes/$classRoomId/subjects',
      );

      final raw = (response.data as List?) ?? [];

      return raw
          .map(
            (item) => ClassSubjectModel.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> assignClassSubjects({
    required String classRoomId,
    required List<Map<String, dynamic>> subjects,
  }) async {
    try {
      await _dio.post(
        '/admin/classes/$classRoomId/subjects',
        data: {'subjects': subjects},
      );
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> assignTeacher({
    required String classRoomId,
    required String subjectId,
    String? teacherProfileId,
  }) async {
    try {
      await _dio.patch(
        '/admin/classes/$classRoomId/subjects/$subjectId/teacher',
        data: {'teacherProfileId': teacherProfileId},
      );
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> updateClassSubjectStatus({
    required String classRoomId,
    required String subjectId,
    required bool isActive,
  }) async {
    try {
      await _dio.patch(
        '/admin/classes/$classRoomId/subjects/$subjectId/status',
        data: {'isActive': isActive},
      );
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<EligibleTeacherModel>> getEligibleTeachers({
    required String classRoomId,
    required String subjectId,
  }) async {
    try {
      final response = await _dio.get(
        '/admin/classes/$classRoomId/subjects/$subjectId/teachers',
      );

      final raw = (response.data as List?) ?? [];

      return raw
          .map(
            (item) => EligibleTeacherModel.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}
