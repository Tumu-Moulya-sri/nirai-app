import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// User-configurable values. Addresses start empty: the app never guesses them.
/// Timing values are provisional defaults until Persons 3 and 4 agree them.
@immutable
class AppSettings {
  const AppSettings({
    this.cameraUrl = '',
    this.controllerUrl = '',
    this.staleFrameMs = 2000,
    this.commandTimeoutMs = 1500,
    this.heartbeatMs = 500,
    this.telemetryStaleMs = 2000,
    this.driveRepeatMs = 200,
    this.speedPercent = 30,
    this.confidenceOverride,
  });

  final String cameraUrl;
  final String controllerUrl;
  final int staleFrameMs;
  final int commandTimeoutMs;
  final int heartbeatMs;
  final int telemetryStaleMs;
  final int driveRepeatMs;
  final int speedPercent;

  /// Null means "use the model package's own threshold".
  final double? confidenceOverride;

  AppSettings copyWith({
    String? cameraUrl,
    String? controllerUrl,
    int? staleFrameMs,
    int? commandTimeoutMs,
    int? heartbeatMs,
    int? telemetryStaleMs,
    int? driveRepeatMs,
    int? speedPercent,
    double? Function()? confidenceOverride,
  }) {
    return AppSettings(
      cameraUrl: cameraUrl ?? this.cameraUrl,
      controllerUrl: controllerUrl ?? this.controllerUrl,
      staleFrameMs: staleFrameMs ?? this.staleFrameMs,
      commandTimeoutMs: commandTimeoutMs ?? this.commandTimeoutMs,
      heartbeatMs: heartbeatMs ?? this.heartbeatMs,
      telemetryStaleMs: telemetryStaleMs ?? this.telemetryStaleMs,
      driveRepeatMs: driveRepeatMs ?? this.driveRepeatMs,
      speedPercent: speedPercent ?? this.speedPercent,
      confidenceOverride: confidenceOverride != null
          ? confidenceOverride()
          : this.confidenceOverride,
    );
  }

  Map<String, Object?> toJson() => {
        'cameraUrl': cameraUrl,
        'controllerUrl': controllerUrl,
        'staleFrameMs': staleFrameMs,
        'commandTimeoutMs': commandTimeoutMs,
        'heartbeatMs': heartbeatMs,
        'telemetryStaleMs': telemetryStaleMs,
        'driveRepeatMs': driveRepeatMs,
        'speedPercent': speedPercent,
        'confidenceOverride': confidenceOverride,
      };

  factory AppSettings.fromJson(Map<String, Object?> json) {
    const d = AppSettings();
    int read(String key, int fallback, int min, int max) {
      final v = json[key];
      return v is num ? v.toInt().clamp(min, max) : fallback;
    }

    final conf = json['confidenceOverride'];
    final camera = json['cameraUrl'];
    final controller = json['controllerUrl'];
    return AppSettings(
      cameraUrl: camera is String ? camera : d.cameraUrl,
      controllerUrl: controller is String ? controller : d.controllerUrl,
      staleFrameMs: read('staleFrameMs', d.staleFrameMs, 300, 10000),
      commandTimeoutMs: read('commandTimeoutMs', d.commandTimeoutMs, 200, 10000),
      heartbeatMs: read('heartbeatMs', d.heartbeatMs, 100, 5000),
      telemetryStaleMs: read('telemetryStaleMs', d.telemetryStaleMs, 300, 10000),
      driveRepeatMs: read('driveRepeatMs', d.driveRepeatMs, 50, 1000),
      speedPercent: read('speedPercent', d.speedPercent, 0, 100),
      confidenceOverride:
          conf is num ? conf.toDouble().clamp(0.0, 1.0) : null,
    );
  }
}

class SettingsStore extends ChangeNotifier {
  /// A null [file] keeps settings in memory only (used by tests).
  SettingsStore(this._file);

  final File? _file;
  AppSettings _value = const AppSettings();
  AppSettings get value => _value;

  String? _lastError;
  String? get lastError => _lastError;

  Future<void> load() async {
    final file = _file;
    if (file == null || !await file.exists()) return;
    try {
      final data = jsonDecode(await file.readAsString());
      if (data is Map<String, Object?>) _value = AppSettings.fromJson(data);
    } on Exception catch (e) {
      _lastError = 'Could not read settings, using defaults: $e';
    }
    notifyListeners();
  }

  Future<void> update(AppSettings next) async {
    _value = next;
    notifyListeners();
    try {
      await _file?.writeAsString(jsonEncode(next.toJson()), flush: true);
      _lastError = null;
    } on FileSystemException catch (e) {
      _lastError = 'Could not save settings: ${e.message}';
      notifyListeners();
    }
  }
}
