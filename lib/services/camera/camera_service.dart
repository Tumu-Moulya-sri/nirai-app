import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../storage/history_store.dart';
import 'jpeg_size.dart';
import 'mjpeg_parser.dart';

enum CameraStatus { disconnected, connecting, connected, stale, error }

@immutable
class CameraFrame {
  const CameraFrame({
    required this.id,
    required this.bytes,
    required this.width,
    required this.height,
    required this.receivedAt,
  });

  final String id;
  final Uint8List bytes;
  final int width;
  final int height;
  final DateTime receivedAt;
}

/// HTTP MJPEG client. Holds only the newest frame, so no backlog can build up.
class CameraService extends ChangeNotifier {
  CameraService({required this.history});

  final HistoryStore history;

  CameraStatus _status = CameraStatus.disconnected;
  CameraStatus get status => _status;
  String? _error;
  String? get error => _error;
  CameraFrame? _frame;
  CameraFrame? get frame => _frame;
  double _fps = 0;
  double get fps => _fps;
  int get framesReceived => _count;

  HttpClient? _client;
  StreamSubscription<List<int>>? _subscription;
  Timer? _watchdog;
  Timer? _retry;
  int _generation = 0;
  int _count = 0;
  int _attempt = 0;
  int _windowCount = 0;
  DateTime _windowStart = DateTime.now();
  DateTime _lastData = DateTime.now();
  Uri? _url;
  Duration _staleAfter = const Duration(seconds: 2);

  bool get wantsConnection => _url != null;

  Future<void> connect(String url, {required Duration staleAfter}) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || !uri.hasScheme || !uri.scheme.startsWith('http') ||
        uri.host.isEmpty) {
      await disconnect();
      _set(CameraStatus.error,
          error: 'Enter a valid http:// camera stream URL in Settings.');
      return;
    }
    await disconnect();
    _url = uri;
    _staleAfter = staleAfter;
    _attempt = 0;
    await _open();
  }

  Future<void> disconnect() async {
    _url = null;
    _retry?.cancel();
    await _close();
    if (_status != CameraStatus.disconnected) {
      history.add(HistoryCategory.connection, 'camera', 'Camera disconnected');
    }
    _set(CameraStatus.disconnected);
  }

  Future<void> _open() async {
    final url = _url;
    if (url == null) return;
    final generation = ++_generation;
    _set(CameraStatus.connecting);
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    _client = client;
    try {
      final request = await client.getUrl(url);
      final response =
          await request.close().timeout(const Duration(seconds: 8));
      if (generation != _generation) return;
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('Camera answered HTTP ${response.statusCode}');
      }
      final boundary = MjpegParser.boundaryFrom(
          response.headers.value(HttpHeaders.contentTypeHeader));
      if (boundary == null) {
        throw const HttpException('Address is not an MJPEG stream');
      }
      final parser = MjpegParser(boundary);
      _lastData = DateTime.now();
      _windowStart = _lastData;
      _windowCount = 0;
      _subscription = response.listen(
        (chunk) {
          final frames = parser.add(chunk);
          if (frames.isNotEmpty) _onFrame(frames.last);
        },
        onError: (Object e) => _fail(generation, '$e'),
        onDone: () => _fail(generation, 'Camera stream ended'),
        cancelOnError: true,
      );
      _watchdog = Timer.periodic(
          const Duration(milliseconds: 250), (_) => _check(generation));
    } on Exception catch (e) {
      _fail(generation, '$e');
    }
  }

  void _onFrame(Uint8List bytes) {
    final size = readJpegSize(bytes);
    if (size == null) return;
    final now = DateTime.now();
    _lastData = now;
    _count++;
    _windowCount++;
    final window = now.difference(_windowStart).inMilliseconds;
    if (window >= 1000) {
      _fps = _windowCount * 1000 / window;
      _windowStart = now;
      _windowCount = 0;
    }
    _frame = CameraFrame(
      id: 'frame-$_count',
      bytes: bytes,
      width: size.width,
      height: size.height,
      receivedAt: now,
    );
    if (_status != CameraStatus.connected) {
      _attempt = 0;
      history.add(HistoryCategory.connection, 'camera', 'Camera streaming');
    }
    _set(CameraStatus.connected);
  }

  void _check(int generation) {
    if (generation != _generation) return;
    final silence = DateTime.now().difference(_lastData);
    if (silence > _staleAfter * 3) {
      _fail(generation, 'No frames from camera');
    } else if (silence > _staleAfter && _status == CameraStatus.connected) {
      _fps = 0;
      history.add(HistoryCategory.warning, 'camera', 'Camera frames stale');
      _set(CameraStatus.stale);
    }
  }

  Future<void> _fail(int generation, String message) async {
    if (generation != _generation) return;
    await _close();
    if (_url == null) return;
    if (_status != CameraStatus.error) {
      history.add(HistoryCategory.warning, 'camera', message);
    }
    _set(CameraStatus.error, error: message);
    final seconds = (1 << _attempt).clamp(1, 10);
    if (_attempt < 4) _attempt++;
    _retry?.cancel();
    _retry = Timer(Duration(seconds: seconds), _open);
  }

  Future<void> _close() async {
    _generation++;
    _watchdog?.cancel();
    _watchdog = null;
    final subscription = _subscription;
    _subscription = null;
    _client?.close(force: true);
    _client = null;
    _frame = null;
    _fps = 0;
    await subscription?.cancel();
  }

  void _set(CameraStatus status, {String? error}) {
    _status = status;
    _error = error;
    notifyListeners();
  }

  @override
  void dispose() {
    _url = null;
    _retry?.cancel();
    _close();
    super.dispose();
  }
}
