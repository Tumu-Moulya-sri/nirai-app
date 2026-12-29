import 'dart:async';
import 'dart:io';

/// Text-message link to the main ESP32. WebSocket is provisional.
abstract class RobotTransport {
  Stream<String> get incoming;
  void send(String message);
  Future<void> close();
}

typedef TransportConnector = Future<RobotTransport> Function(Uri uri);

class WebSocketTransport implements RobotTransport {
  WebSocketTransport._(this._socket);

  final WebSocket _socket;

  static Future<RobotTransport> connect(Uri uri) async {
    final socket = await WebSocket.connect(uri.toString())
        .timeout(const Duration(seconds: 5));
    return WebSocketTransport._(socket);
  }

  @override
  Stream<String> get incoming =>
      _socket.where((m) => m is String).cast<String>();

  @override
  void send(String message) => _socket.add(message);

  @override
  Future<void> close() async {
    await _socket
        .close()
        .timeout(const Duration(seconds: 1), onTimeout: () => null);
  }
}
