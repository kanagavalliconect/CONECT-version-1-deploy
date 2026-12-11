
import 'package:socket_io_client/socket_io_client.dart' as IO;

import '../../../../core/network/dio_client.dart';

class SocialChatSocketService {
  IO.Socket? _socket;

  bool get isConnected => _socket?.connected ?? false;

  Future<void> connect() async {
    if (_socket?.connected ?? false) return;

    // Reuse an existing socket if it is already connecting.
    if (_socket != null) return;

    final token = await DioClient.instance.getAccessToken();

    if (token == null || token.isEmpty) {
      throw Exception('Authentication token not found. Please log in again.');
    }

    final baseUrl = DioClient.instance.client.options.baseUrl;

    _socket = IO.io(
      '$baseUrl/social-chat',
      IO.OptionBuilder()
          .setTransports(['websocket'])
          .setAuth({'token': token})
          .disableAutoConnect()
          .enableReconnection()
          .build(),
    );

    _socket!
      ..onConnect((_) {
        debugPrint('Social chat connected');
      })
      ..onDisconnect((_) {
        debugPrint('Social chat disconnected');
      })
      ..onConnectError((error) {
        debugPrint('Social chat connection error: $error');
      })
      ..onError((error) {
        debugPrint('Social chat socket error: $error');
      });

    _socket!.connect();
  }

  void onNewMessage(void Function(dynamic data) callback) {
    _socket?.on('message:new', callback);
  }

  void onMessageRead(void Function(dynamic data) callback) {
    _socket?.on('message:read', callback);
  }

  void onTypingStart(void Function(dynamic data) callback) {
    _socket?.on('typing:start', callback);
  }

  void onTypingStop(void Function(dynamic data) callback) {
    _socket?.on('typing:stop', callback);
  }

  void removeNewMessageListener() {
    _socket?.off('message:new');
  }

  void removeMessageReadListener() {
    _socket?.off('message:read');
  }

  void startTyping(String receiverId) {
    _socket?.emit('typing:start', {'receiverId': receiverId});
  }

  void stopTyping(String receiverId) {
    _socket?.emit('typing:stop', {'receiverId': receiverId});
  }

  void dispose() {
    _socket?.dispose();
    _socket = null;
  }
}
