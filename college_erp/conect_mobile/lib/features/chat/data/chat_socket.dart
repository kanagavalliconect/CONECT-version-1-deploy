import 'package:socket_io_client/socket_io_client.dart' as IO;

import '../../../../core/network/dio_client.dart';

class ChatSocket {
  static IO.Socket? _socket;
  static String? _currentUserId;

  static String get _url => '${DioClient.origin}/chat';

  static IO.Socket connect(String userId) {
    if (_socket != null && _currentUserId == userId) {
      return _socket!;
    }
    disconnect();
    _currentUserId = userId;

    _socket = IO.io(
      _url,
      IO.OptionBuilder()
          .setTransports(['websocket'])
          .disableAutoConnect()
          .enableReconnection()
          .setReconnectionAttempts(5)
          .setReconnectionDelay(1000)
          .build(),
    );

    _socket!.onConnect((_) {
      _socket!.emit('user:join', {'userId': userId});
    });

    _socket!.onDisconnect((_) {});

    _socket!.onConnectError((_) {});

    _socket!.connect();
    return _socket!;
  }

  static void disconnect() {
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
    _currentUserId = null;
  }

  static IO.Socket? get socket => _socket;

  static bool get isConnected => _socket?.connected ?? false;
}