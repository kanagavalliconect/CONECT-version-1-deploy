
import '../../../../core/network/dio_client.dart';
import '../models/notification_model.dart';

class NotificationRepository {
  final _dio = DioClient.instance.client;

  Future<List<NotificationModel>> getNotifications() async {
    final response = await _dio.get('/notifications');
    final data = response.data;

    final List<dynamic> items = data is List
        ? data
        : data is Map && data['data'] is List
            ? data['data'] as List
            : [];

    return items
        .whereType<Map>()
        .map(
          (item) => NotificationModel.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();
  }

  Future<int> getUnreadCount() async {
    final response = await _dio.get('/notifications/unread-count');
    final data = response.data;

    if (data is Map) {
      return int.tryParse(data['count']?.toString() ?? '') ?? 0;
    }

    return 0;
  }

  Future<void> markAsRead(String notificationId) async {
    await _dio.patch('/notifications/$notificationId/read');
  }

  Future<void> markAllAsRead() async {
    await _dio.patch('/notifications/read-all');
  }
}
