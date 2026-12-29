import 'dart:async';

import 'package:flutter/foundation.dart';

import '../camera/camera_service.dart';
import '../storage/history_store.dart';
import '../storage/settings_store.dart';
import 'detection.dart';
import 'detector.dart';

enum ModelStatus { loading, ready, unavailable }

/// Runs the detector on the newest frame only. Frames that arrive while the
/// model is busy are dropped, never queued.
class InferenceService extends ChangeNotifier {
  InferenceService({
    required this.detector,
    required this.camera,
    required this.settings,
    required this.history,
  });

  final Detector detector;
  final CameraService camera;
  final SettingsStore settings;
  final HistoryStore history;

  ModelStatus _status = ModelStatus.loading;
  ModelStatus get status => _status;
  String? _error;
  String? get error => _error;

  DetectionResult? _result;
  CameraFrame? _analysed;
  Duration? _latency;
  Duration? get latency => _latency;
  int _dropped = 0;
  int get droppedFrames => _dropped;

  bool _busy = false;
  bool _disposed = false;
  String? _lastFrameId;
  String _lastSummary = '';
  DateTime _lastLogged = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _expiry;

  double get threshold =>
      settings.value.confidenceOverride ?? detector.defaultConfidence;

  Duration get _maxAge => Duration(milliseconds: settings.value.staleFrameMs);

  bool get _fresh {
    final frame = _analysed;
    return frame != null &&
        DateTime.now().difference(frame.receivedAt) <= _maxAge &&
        camera.status == CameraStatus.connected;
  }

  /// The frame the current boxes belong to, or null if they are stale.
  CameraFrame? get analysedFrame => _fresh ? _analysed : null;

  /// Fresh detections above the threshold. Empty when stale.
  List<Detection> get detections => !_fresh
      ? const []
      : _result!.detections
          .where((d) => d.confidence >= threshold)
          .toList(growable: false);

  Future<void> start() async {
    try {
      await detector.load();
      _status = ModelStatus.ready;
    } catch (e) {
      _status = ModelStatus.unavailable;
      _error = e is StateError ? e.message : '$e';
    }
    camera.addListener(_onCamera);
    _notify();
  }

  void _onCamera() {
    if (camera.status != CameraStatus.connected) {
      if (_result != null) {
        _result = null;
        _analysed = null;
        _notify();
      }
      return;
    }
    final frame = camera.frame;
    if (_status != ModelStatus.ready || frame == null) return;
    if (frame.id == _lastFrameId) return;
    _lastFrameId = frame.id;
    if (_busy) {
      _dropped++;
      return;
    }
    _run(frame);
  }

  Future<void> _run(CameraFrame frame) async {
    _busy = true;
    final watch = Stopwatch()..start();
    try {
      final result = await detector.detect(frame);
      if (_disposed || camera.status != CameraStatus.connected) return;
      if (result.frameId != frame.id ||
          result.imageWidth != frame.width ||
          result.imageHeight != frame.height) {
        throw StateError('Model result does not match its source frame.');
      }
      _latency = watch.elapsed;
      _result = result;
      _analysed = frame;
      _error = null;
      _expiry?.cancel();
      _expiry = Timer(_maxAge, _notify);
      _logChange();
      _notify();
    } catch (e) {
      _result = null;
      _analysed = null;
      final message = 'Inference failed: $e';
      if (_error != message) {
        history.add(HistoryCategory.warning, 'ai', message);
      }
      _error = message;
      _notify();
    } finally {
      _busy = false;
    }
  }

  /// Logs only when the set of classes changes, at most once every 5 s.
  void _logChange() {
    final counts = <String, int>{};
    for (final d in detections) {
      counts[d.className] = (counts[d.className] ?? 0) + 1;
    }
    final keys = counts.keys.toList()..sort();
    final summary = keys.map((k) => '${counts[k]} $k').join(', ');
    final now = DateTime.now();
    if (summary == _lastSummary ||
        now.difference(_lastLogged) < const Duration(seconds: 5)) {
      return;
    }
    _lastSummary = summary;
    _lastLogged = now;
    if (summary.isNotEmpty) {
      history.add(HistoryCategory.detection, 'ai', 'Detected $summary',
          status: 'candidate');
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _expiry?.cancel();
    camera.removeListener(_onCamera);
    detector.dispose();
    super.dispose();
  }
}
