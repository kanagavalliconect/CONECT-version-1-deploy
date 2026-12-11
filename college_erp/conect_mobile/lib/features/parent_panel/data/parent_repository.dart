import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';

/// Read-only, child-scoped data for the logged-in parent.
/// The backend derives the child from the parent token (User.parentOf);
/// no student id is ever sent from the client.
class ParentRepository {
  Dio get _dio => DioClient.instance.client;

  Future<Map<String, dynamic>> dashboard() async {
    final res = await _dio.get('/me/parent/dashboard');
    return (res.data as Map).cast<String, dynamic>();
  }

  Future<List<Map<String, dynamic>>> exams({String? childId}) async =>
      _list('/me/parent/exams', childId);
  Future<List<Map<String, dynamic>>> results({String? childId}) async =>
      _list('/me/parent/results', childId);
  Future<List<Map<String, dynamic>>> homework({String? childId}) async =>
      _list('/me/parent/homework', childId);
  Future<List<Map<String, dynamic>>> attendance({String? childId}) async =>
      _list('/me/parent/attendance', childId);
  Future<List<Map<String, dynamic>>> periodAttendance({String? childId}) async =>
      _list('/me/parent/period-attendance', childId);
  Future<List<Map<String, dynamic>>> fees({String? childId}) async =>
      _list('/me/parent/fees', childId);
  Future<List<Map<String, dynamic>>> subjects({String? childId}) async =>
      _list('/me/parent/subjects', childId);
  Future<List<Map<String, dynamic>>> notifications({String? childId}) async =>
      _list('/me/parent/notifications', childId);

  Future<int> unreadCount({String? childId}) async {
    try {
      final res = await _dio.get('/me/parent/unread-count',
          queryParameters: {if (childId != null) 'childId': childId});
      return (res.data as num?)?.toInt() ?? 0;
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> markRead(String id, {String? childId}) async {
    try {
      await _dio.patch('/me/parent/notifications/$id/read',
          queryParameters: {if (childId != null) 'childId': childId});
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> markAllRead({String? childId}) async {
    try {
      await _dio.patch('/me/parent/notifications/read-all',
          queryParameters: {if (childId != null) 'childId': childId});
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<Map<String, dynamic>>> _list(String path, String? childId) async {
    try {
      final res = await _dio.get(path,
          queryParameters: {if (childId != null) 'childId': childId});
      final data = (res.data as List?) ?? [];
      return data
          .map((e) => (e as Map).cast<String, dynamic>())
          .toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}

final parentRepositoryProvider = ParentRepository();