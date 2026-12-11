import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:socket_io_client/socket_io_client.dart' as IO;

class ChatSocket {
  static IO.Socket? _socket;
  static const _url = String.fromEnvironment(
    'COLLEGE_SOCKET_URL',
    defaultValue: 'http://localhost:3001',
  );

  static String get _socketUrl {
    if (const String.fromEnvironment('COLLEGE_SOCKET_URL').isNotEmpty) return _url;
    if (kIsWeb) return _url;
    if (Platform.isAndroid) return 'http://10.0.2.2:3001';
    return _url;
  }

  static IO.Socket connect(String userId) {
    disconnect();
    _socket = IO.io(
      _socketUrl,
      IO.OptionBuilder()
          .setTransports(['websocket'])
          .disableAutoConnect()
          .build(),
    );
    _socket!.onConnect((_) {
      _socket!.emit('user:join', {'userId': userId});
    });
    _socket!.onDisconnect((_) {});
    _socket!.connect();
    return _socket!;
  }

  static void disconnect() {
    _socket?.dispose();
    _socket = null;
  }

  static IO.Socket? get socket => _socket;
}
