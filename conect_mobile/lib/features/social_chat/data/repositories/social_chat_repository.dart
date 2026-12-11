
import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';
import '../models/social_message_model.dart';
import '../models/social_thread_model.dart';
import '../models/social_user_model.dart';

class SocialChatRepository {
  final Dio _dio = DioClient.instance.client;

  List<dynamic> _extractList(dynamic response) {
    if (response is List) return response;

    if (response is Map) {
      final data = response['data'];
      if (data is List) return data;

      final users = response['users'];
      if (users is List) return users;

      final results = response['results'];
      if (results is List) return results;
    }

    return [];
  }

  Future<List<SocialUserModel>> searchUsers(String query) async {
    final searchTerm =
        query.trim().replaceFirst(RegExp(r'^@'), '');

    if (searchTerm.length < 2) {
      return [];
    }

    try {
      final response = await _dio.get(
        '/profiles/search',
        queryParameters: {
          'username': searchTerm,
        },
      );

      return _extractList(response.data)
          .whereType<Map>()
          .map(
            (item) => SocialUserModel.fromJson(
              Map<String, dynamic>.from(item),
            ),
          )
          .toList();
    } on DioException catch (e) {
      print('SOCIAL SEARCH STATUS: ${e.response?.statusCode}');
      print('SOCIAL SEARCH BODY: ${e.response?.data}');
      print('SOCIAL SEARCH URL: ${e.requestOptions.uri}');
      rethrow;
    }
  }

  Future<List<SocialThreadModel>> getThreads() async {
    final response = await _dio.get('/social-chat/threads');

    return _extractList(response.data)
        .whereType<Map>()
        .map(
          (item) => SocialThreadModel.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();
  }

  Future<int> getUnreadCount() async {
    final response = await _dio.get('/social-chat/unread-count');
    final data = response.data;

    if (data is Map) {
      final count = data['count'] ?? data['unreadCount'];
      if (count is num) return count.toInt();
    }

    if (data is num) return data.toInt();

    return 0;
  }

  Future<List<SocialMessageModel>> getMessages(
    String partnerId,
  ) async {
    final response = await _dio.get(
      '/social-chat/messages/$partnerId',
    );

    return _extractList(response.data)
        .whereType<Map>()
        .map(
          (item) => SocialMessageModel.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();
  }

  Future<void> createConversation(String partnerId) async {
    await _dio.post(
      '/social-chat/conversations/$partnerId',
    );
  }

  Future<SocialMessageModel> sendMessage({
    required String partnerId,
    required String content,
  }) async {
    final response = await _dio.post(
      '/social-chat/messages/$partnerId',
      data: {'content': content},
    );

    return SocialMessageModel.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }

  Future<void> markRead(String partnerId) async {
    await _dio.post('/social-chat/messages/$partnerId/read');
  }
}
