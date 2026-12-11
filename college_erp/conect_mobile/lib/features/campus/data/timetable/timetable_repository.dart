import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';
import 'timetable_models.dart';

class TimetableRepository {
  final Dio _dio = DioClient.instance.client;

  String _base(String collegeId) => '/colleges/$collegeId/timetable';

  Future<TimetableConfigModel> getConfig({
    required String collegeId,
    required String offeringId,
    required String semesterId,
  }) async {
    try {
      final res = await _dio.get('${_base(collegeId)}/config', queryParameters: {
        'offeringId': offeringId,
        'semesterId': semesterId,
      });
      return TimetableConfigModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> saveConfig({
    required String collegeId,
    required String offeringId,
    required String semesterId,
    required int periodsPerDay,
    required int periodDuration,
    required String startTime,
    required bool showBreaks,
    required List<String> workingDays,
  }) async {
    try {
      await _dio.put('${_base(collegeId)}/config', data: {
        'courseOfferingId': offeringId,
        'semesterId': semesterId,
        'periodsPerDay': periodsPerDay,
        'periodDuration': periodDuration,
        'startTime': startTime,
        'showBreaks': showBreaks,
        'workingDays': workingDays,
      });
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<TimetableSubjectModel>> getSubjects({
    required String collegeId,
    required String offeringId,
    required String semesterId,
  }) async {
    try {
      final res = await _dio.get('${_base(collegeId)}/subjects', queryParameters: {
        'offeringId': offeringId,
        'semesterId': semesterId,
      });
      final raw = (res.data as List?) ?? [];
      return raw
          .map((e) => TimetableSubjectModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<TimetableEntryModel>> getTimetable({
    required String collegeId,
    required String offeringId,
    required String semesterId,
  }) async {
    try {
      final res = await _dio.get(_base(collegeId), queryParameters: {
        'offeringId': offeringId,
        'semesterId': semesterId,
      });
      final raw = (res.data as List?) ?? [];
      return raw
          .map((e) => TimetableEntryModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> saveTimetable({
    required String collegeId,
    required String offeringId,
    required String semesterId,
    required List<Map<String, dynamic>> entries,
  }) async {
    try {
      await _dio.put(_base(collegeId), data: {
        'courseOfferingId': offeringId,
        'semesterId': semesterId,
        'entries': entries,
      });
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}