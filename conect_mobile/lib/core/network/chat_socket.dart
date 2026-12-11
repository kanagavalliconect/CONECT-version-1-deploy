import 'package:socket_io_client/socket_io_client.dart' as IO;
import '../config/env.dart';

class ChatSocket {
  static IO.Socket? _socket;

  static String get _url {
    return Env.apiRootUrl;
  }

  static IO.Socket connect(String userId) {
    disconnect();
    _socket = IO.io(
      _url,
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
