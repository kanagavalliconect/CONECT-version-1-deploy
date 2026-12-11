
import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../models/message_model.dart';

class ChatRepository {
  Dio get _dio => DioClient.instance.client;

  void _logError(String api, DioException e) {
    print('\n========== CHAT API ERROR ==========');
    print('API: $api');
    print('Status Code: ${e.response?.statusCode}');
    print('Request URL: ${e.requestOptions.uri}');
    print('Response Data: ${e.response?.data}');
    print('Request Method: ${e.requestOptions.method}');
    print('====================================\n');
  }

  Future<List<ChatThread>> getThreads() async {
    try {
      final res = await _dio.get('/chat/threads');

      final list = (res.data as List?) ?? [];

      return list
          .map((j) => ChatThread.fromJson(j as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      _logError('/chat/threads', e);
      throw DioClient.handleError(e);
    }
  }

  Future<List<MessageModel>> getMessages(String partnerId) async {
    try {
      final res = await _dio.get('/chat/messages/$partnerId');

      final list = (res.data as List?) ?? [];

      return list
          .map((j) => MessageModel.fromJson(j as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      _logError('/chat/messages/$partnerId', e);
      throw DioClient.handleError(e);
    }
  }

  Future<MessageModel> sendMessage(
    String partnerId,
    String content,
  ) async {
    try {
      final res = await _dio.post(
        '/chat/messages/$partnerId',
        data: {'content': content},
      );

      return MessageModel.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      _logError('/chat/messages/$partnerId', e);
      throw DioClient.handleError(e);
    }
  }
}
