
import 'package:socket_io_client/socket_io_client.dart' as IO;

import '../../../core/config/env.dart';
import '../../../core/network/dio_client.dart';

class ChatSocket {
  static IO.Socket? _socket;
  static String? _currentUserId;

  static String get _url {
    return '${Env.apiRootUrl}/chat';
  }

  static Future<IO.Socket> connect(String userId) async {
    final token = await DioClient.instance.getAccessToken();

    if (token == null || token.isEmpty) {
      throw Exception('Authentication token not found. Please login again.');
    }

    if (_socket != null && _currentUserId == userId) {
      return _socket!;
    }

    disconnect();

    _currentUserId = userId;

    _socket = IO.io(
      _url,
      IO.OptionBuilder()
          .setTransports(['websocket'])
          .setAuth({
            'token': token,
          })
          .disableAutoConnect()
          .enableReconnection()
          .setReconnectionAttempts(5)
          .setReconnectionDelay(1000)
          .build(),
    );

    _socket!.onConnect((_) {
      print('CHAT SOCKET CONNECTED');
    });

    _socket!.onConnectError((error) {
      print('CHAT SOCKET CONNECTION ERROR: $error');
    });

    _socket!.onDisconnect((_) {
      print('CHAT SOCKET DISCONNECTED');
    });

    _socket!.connect();

    return _socket!;
  }

  static IO.Socket? get socket => _socket;

  static void disconnect() {
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
    _currentUserId = null;
  }
}
