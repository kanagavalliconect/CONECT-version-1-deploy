import 'dart:typed_data';
import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import 'models/notification_model.dart';

class NotificationsRepository {
  Dio get _dio => DioClient.instance.client;

  // Announcements (admin)
  Future<AnnouncementModel> createAnnouncement(
    Map<String, dynamic> fields, {
    Uint8List? attachment,
    String? overrideCollegeId,
  }) async {
    try {
      final fd = FormData.fromMap({
        ...fields.map((k, v) => MapEntry(k, v == null ? '' : '$v')),
        if (attachment != null)
          'attachment': MultipartFile.fromBytes(attachment, filename: 'attachment.png'),
      });
      final res = await _dio.post('/notifications/announcements', data: fd,
          queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return AnnouncementModel.fromJson((res.data as Map).cast<String, dynamic>());
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<AnnouncementModel>> listAnnouncements({String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/notifications/announcements', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      final data = (res.data['data'] as List?) ?? [];
      return data.map((e) => AnnouncementModel.fromJson((e as Map).cast<String, dynamic>())).toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> deleteAnnouncement(String id, {String? overrideCollegeId}) async {
    try {
      await _dio.delete('/notifications/announcements/$id', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // Events
  Future<CampusEventModel> createEvent(
    Map<String, dynamic> fields, {
    Uint8List? image,
    String? overrideCollegeId,
  }) async {
    try {
      final fd = FormData.fromMap({
        ...fields.map((k, v) => MapEntry(k, v == null ? '' : '$v')),
        if (image != null) 'image': MultipartFile.fromBytes(image, filename: 'event.png'),
      });
      final res = await _dio.post('/notifications/events', data: fd,
          queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      return CampusEventModel.fromJson((res.data as Map).cast<String, dynamic>());
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<List<CampusEventModel>> listEvents({String? overrideCollegeId}) async {
    try {
      final res = await _dio.get('/notifications/events', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
      final data = (res.data['data'] as List?) ?? [];
      return data.map((e) => CampusEventModel.fromJson((e as Map).cast<String, dynamic>())).toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> deleteEvent(String id, {String? overrideCollegeId}) async {
    try {
      await _dio.delete('/notifications/events/$id', queryParameters: {
        if (overrideCollegeId != null) 'overrideCollegeId': overrideCollegeId,
      });
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  // Notifications (self)
  Future<List<NotificationModel>> listMine({bool unread = false, int page = 1, int take = 20}) async {
    try {
      final res = await _dio.get('/notifications', queryParameters: {
        'unread': unread.toString(),
        'page': page,
        'take': take,
      });
      final data = (res.data['data'] as List?) ?? [];
      return data.map((e) => NotificationModel.fromJson((e as Map).cast<String, dynamic>())).toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<int> unreadCount() async {
    try {
      final res = await _dio.get('/notifications/unread-count');
      return (res.data['count'] as num?)?.toInt() ?? 0;
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> markRead(String id) async {
    try {
      await _dio.patch('/notifications/$id/read');
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> markAllRead() async {
    try {
      await _dio.patch('/notifications/read-all');
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}

final notificationsRepositoryProvider = NotificationsRepository();