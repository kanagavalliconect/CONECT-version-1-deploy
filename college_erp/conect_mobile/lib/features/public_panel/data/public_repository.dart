import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/dio_client.dart';

/// Public (non-college) user data. The backend derives everything from the
/// caller's token; nothing college-specific is sent from the client.
class PublicRepository {
  Dio get _dio => DioClient.instance.client;

  Future<List<Map<String, dynamic>>> notifications() async {
    try {
      final res = await _dio.get('/me/public/notifications');
      final data = (res.data as List?) ?? [];
      return data.map((e) => (e as Map).cast<String, dynamic>()).toList();
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<int> unreadCount() async {
    try {
      final res = await _dio.get('/me/public/unread-count');
      return (res.data as num?)?.toInt() ?? 0;
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> markRead(String id) async {
    try {
      await _dio.patch('/me/public/notifications/$id/read');
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }

  Future<void> markAllRead() async {
    try {
      await _dio.patch('/me/public/notifications/read-all');
    } on DioException catch (e) {
      throw DioClient.handleError(e);
    }
  }
}

final publicRepositoryProvider = PublicRepository();

/// Live unread notification count for the public user. Watch + invalidate to
/// refresh the bell badge (e.g. after a new warning / post removal).
final publicUnreadProvider =
    FutureProvider.autoDispose<int>((ref) async {
  return publicRepositoryProvider.unreadCount();
});