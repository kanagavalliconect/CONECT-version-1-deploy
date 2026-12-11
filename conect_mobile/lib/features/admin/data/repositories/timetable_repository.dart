import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';
import '../models/timetable_model.dart';

class TimetableRepository {
  Dio get _dio => DioClient.instance.client;

  Future<TimetableConfigurationModel> configuration({
    required String classRoomId,
    String? academicYear,
  }) async {
    try {
      final response = await _dio.get(
        '/admin/timetable/configuration',
        queryParameters: {
          'classRoomId': classRoomId,
          if (academicYear != null && academicYear.isNotEmpty)
            'academicYear': academicYear,
        },
      );
      return TimetableConfigurationModel.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<Map<String, dynamic>>> history({
    required String classRoomId,
    String? academicYear,
  }) async {
    try {
      final response = await _dio.get(
        '/admin/timetable/history/$classRoomId',
        queryParameters: {
          if (academicYear != null && academicYear.isNotEmpty)
            'academicYear': academicYear,
        },
      );
      final raw = (response.data as List?) ?? const [];
      return raw.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  Future<void> saveDraft({
    required String classRoomId,
    required String academicYear,
    required List<int> workingDays,
    required Map<String, dynamic> configuration,
    required List<TimetableModel> allocations,
  }) =>
      _savePlan(
        '/admin/timetable/draft',
        classRoomId,
        academicYear,
        workingDays,
        configuration,
        allocations,
      );

  Future<void> validateEntry({
    required String classRoomId,
    required int dayOfWeek,
    required int period,
    required String subject,
    String? teacherId,
    required String startTime,
    required String endTime,
    String? room,
    String? excludeId,
  }) async {
    try {
      await _dio.post('/admin/timetable/validate', data: {
        'classRoomId': classRoomId,
        'dayOfWeek': dayOfWeek,
        'period': period,
        'subject': subject,
        'teacherId': teacherId,
        'startTime': startTime,
        'endTime': endTime,
        if (room != null && room.isNotEmpty) 'room': room,
        if (excludeId != null && excludeId.isNotEmpty) 'excludeId': excludeId,
      });
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> publish({
    required String classRoomId,
    required String academicYear,
    required List<int> workingDays,
    required Map<String, dynamic> configuration,
    required List<TimetableModel> allocations,
  }) =>
      _savePlan(
        '/admin/timetable/publish',
        classRoomId,
        academicYear,
        workingDays,
        configuration,
        allocations,
      );

  Future<void> _savePlan(
    String path,
    String classRoomId,
    String academicYear,
    List<int> workingDays,
    Map<String, dynamic> configuration,
    List<TimetableModel> allocations,
  ) async {
    try {
      await _dio.post(path, data: {
        'classRoomId': classRoomId,
        'academicYear': academicYear,
        'workingDays': workingDays,
        'configuration': configuration,
        'allocations': allocations.map((entry) => entry.toPlanJson()).toList(),
      });
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<TimetableModel>> list({String? classRoomId}) async {
    try {
      final response = await _dio.get(
        '/admin/timetable',
        queryParameters: {
          if (classRoomId != null && classRoomId.isNotEmpty)
            'classRoomId': classRoomId,
        },
      );

      final raw = (response.data as List?) ?? [];

      return raw
          .map(
            (item) => TimetableModel.fromJson(
              item as Map<String, dynamic>,
            ),
          )
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> create({
    required String classRoomId,
    required int dayOfWeek,
    required int period,
    required String subject,
    String? teacherId,
    required String startTime,
    required String endTime,
    String? room,
  }) async {
    try {
      await _dio.post(
        '/admin/timetable',
        data: {
          'classRoomId': classRoomId,
          'dayOfWeek': dayOfWeek,
          'period': period,
          'subject': subject,
          'teacherId': teacherId,
          'startTime': startTime,
          'endTime': endTime,
          if (room != null && room.isNotEmpty) 'room': room,
        },
      );
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> update(
    String id, {
    required String classRoomId,
    required int dayOfWeek,
    required int period,
    required String subject,
    String? teacherId,
    required String startTime,
    required String endTime,
    String? room,
  }) async {
    try {
      await _dio.put(
        '/admin/timetable/$id',
        data: {
          'classRoomId': classRoomId,
          'dayOfWeek': dayOfWeek,
          'period': period,
          'subject': subject,
          'teacherId': teacherId,
          'startTime': startTime,
          'endTime': endTime,
          if (room != null && room.isNotEmpty) 'room': room,
        },
      );
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> delete(String id) async {
    try {
      await _dio.delete('/admin/timetable/$id');
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}
