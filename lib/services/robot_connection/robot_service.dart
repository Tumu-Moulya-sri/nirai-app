import 'dart:async';

import 'package:flutter/foundation.dart';

import '../storage/history_store.dart';
import '../storage/settings_store.dart';
import 'robot_protocol.dart';
import 'robot_transport.dart';

enum LinkStatus { disconnected, connecting, connected, error }

enum CommandStatus {
  pending('Pending'),
  accepted('Accepted'),
  rejected('Rejected'),
  timedOut('Timed out'),
  failed('Failed');

  const CommandStatus(this.label);
  final String label;
}

class CommandRecord {
  CommandRecord(this.id, this.command, this.sentAt);
  final String id;
  final RobotCommand command;
  final DateTime sentAt;
  CommandStatus status = CommandStatus.pending;
  String? reason;
}

class RobotService extends ChangeNotifier {
  RobotService({
    required this.settings,
    required this.history,
    this.connector = WebSocketTransport.connect,
    this.codec = const RobotCodec(),
  });

  final SettingsStore settings;
  final HistoryStore history;
  final TransportConnector connector;
  final RobotCodec codec;

  static const _maxRecords = 30;

  LinkStatus _status = LinkStatus.disconnected;
  LinkStatus get status => _status;
  String? _error;
  String? get error => _error;
  Telemetry? _telemetry;
  Telemetry? get telemetry => _telemetry;
  String? _protocolWarning;
  String? get protocolWarning => _protocolWarning;

  final List<CommandRecord> _records = [];

  /// Newest first.
  List<CommandRecord> get commands => List.unmodifiable(_records.reversed);

  RobotTransport? _transport;
  StreamSubscription<String>? _subscription;
  Timer? _heartbeat;
  Timer? _retry;
  Timer? _drive;
  Timer? _staleTimer;
  final Map<String, Timer> _timeouts = {};
  Uri? _url;
  int _generation = 0;
  int _sequence = 0;
  int _attempt = 0;
  bool _versionMismatch = false;
  bool _disposed = false;
  DriveDirection? _driving;
  DriveDirection? get driving => _driving;

  bool get connected => _status == LinkStatus.connected;

  /// Telemetry that is recent enough to act on.
  Telemetry? get liveTelemetry {
    final t = _telemetry;
    if (t == null || !connected) return null;
    final age = DateTime.now().difference(t.receivedAt);
    return age.inMilliseconds <= settings.value.telemetryStaleMs ? t : null;
  }

  /// Why movement is blocked, or null if the app may request it.
  String? blockReason([DriveDirection? direction]) {
    if (!connected) return 'Controller not connected';
    if (_versionMismatch) return 'Protocol version mismatch';
    final t = liveTelemetry;
    if (t == null) return 'No fresh telemetry from controller';
    if (t.emergencyStop != false) {
      return t.emergencyStop == true
          ? 'Emergency stop is active'
          : 'Emergency stop state unknown';
    }
    if (t.mode != 'manual') return 'Controller is not in manual mode';
    if (!t.capabilities.contains('drive')) {
      return 'Controller does not report drive support';
    }
    // Fail safe: forward needs a positively clear path.
    if (direction == DriveDirection.forward &&
        t.obstacle != ObstacleState.clear) {
      return t.obstacle == ObstacleState.detected
          ? 'Obstacle ahead'
          : 'Obstacle sensor unknown';
    }
    return null;
  }

  Future<void> connect(String url) async {
    final uri = Uri.tryParse(url.trim());
    await disconnect();
    if (uri == null || !uri.hasScheme || !uri.scheme.startsWith('ws') ||
        uri.host.isEmpty) {
      _set(LinkStatus.error,
          error: 'Enter a valid ws:// controller URL in Settings.');
      return;
    }
    _url = uri;
    _attempt = 0;
    await _open();
  }

  Future<void> disconnect() async {
    if (connected) stop();
    _url = null;
    _retry?.cancel();
    final wasOpen = _transport != null;
    await _close('Disconnected by operator');
    if (wasOpen) {
      history.add(HistoryCategory.connection, 'controller', 'Disconnected');
    }
    _set(LinkStatus.disconnected);
  }

  Future<void> _open() async {
    final url = _url;
    if (url == null) return;
    final generation = ++_generation;
    _set(LinkStatus.connecting);
    try {
      final transport = await connector(url);
      if (generation != _generation) {
        await transport.close();
        return;
      }
      _transport = transport;
      _versionMismatch = false;
      _protocolWarning = null;
      _attempt = 0;
      _subscription = transport.incoming.listen(
        _onMessage,
        onError: (Object e) => _lost(generation, '$e'),
        onDone: () => _lost(generation, 'Controller closed the connection'),
        cancelOnError: true,
      );
      // Old commands are never replayed: nothing is queued across links.
      _heartbeat = Timer.periodic(
        Duration(milliseconds: settings.value.heartbeatMs),
        (_) => _raw(codec.encodeHeartbeat(_nextId())),
      );
      history.add(HistoryCategory.connection, 'controller', 'Connected');
      _set(LinkStatus.connected);
    } catch (e) {
      _lost(generation, '$e');
    }
  }

  Future<void> _lost(int generation, String message) async {
    if (generation != _generation) return;
    await _close(message);
    if (_url == null) return;
    if (_status != LinkStatus.error) {
      history.add(HistoryCategory.warning, 'controller', message);
    }
    _set(LinkStatus.error, error: message);
    final seconds = (1 << _attempt).clamp(1, 10);
    if (_attempt < 4) _attempt++;
    _retry?.cancel();
    _retry = Timer(Duration(seconds: seconds), _open);
  }

  Future<void> _close(String reason) async {
    _generation++;
    _heartbeat?.cancel();
    _staleTimer?.cancel();
    _drive?.cancel();
    _driving = null;
    for (final timer in _timeouts.values) {
      timer.cancel();
    }
    _timeouts.clear();
    for (final record in _records) {
      if (record.status == CommandStatus.pending) {
        record.status = CommandStatus.failed;
        record.reason = reason;
      }
    }
    _telemetry = null;
    final subscription = _subscription;
    final transport = _transport;
    _subscription = null;
    _transport = null;
    await subscription?.cancel();
    try {
      await transport?.close();
    } catch (_) {
      // The link is already gone.
    }
  }

  void _onMessage(String text) {
    switch (codec.decode(text)) {
      case AckMessage(:final messageId, :final accepted, :final reason):
        _finish(
          messageId,
          accepted ? CommandStatus.accepted : CommandStatus.rejected,
          reason,
        );
      case TelemetryMessage(:final telemetry):
        final previous = _telemetry;
        _telemetry = telemetry;
        if (previous?.mode != telemetry.mode && telemetry.mode != null) {
          history.add(HistoryCategory.mode, 'controller',
              'Mode is ${telemetry.mode}');
        }
        if (telemetry.emergencyStop == true &&
            previous?.emergencyStop != true) {
          history.add(HistoryCategory.stop, 'controller',
              'Emergency stop active');
        }
        _staleTimer?.cancel();
        _staleTimer = Timer(
          Duration(milliseconds: settings.value.telemetryStaleMs + 50),
          _onTelemetryStale,
        );
        if (_driving != null && blockReason(_driving) != null) stop();
      case InvalidMessage(:final reason, :final versionMismatch):
        _versionMismatch = _versionMismatch || versionMismatch;
        if (_protocolWarning != reason) {
          history.add(HistoryCategory.warning, 'controller',
              'Ignored message: $reason');
        }
        _protocolWarning = reason;
        if (versionMismatch && _driving != null) stop();
    }
    _notify();
  }

  void _onTelemetryStale() {
    if (_driving != null) stop();
    history.add(HistoryCategory.warning, 'controller', 'Telemetry stale');
    _notify();
  }

  /// Sends a command. Returns null when it could not be sent.
  CommandRecord? send(RobotCommand command, {bool log = true}) {
    if (!connected) return null;
    final record = CommandRecord(_nextId(), command, DateTime.now());
    _records.add(record);
    if (_records.length > _maxRecords) _records.removeAt(0);
    _timeouts[record.id] = Timer(
      Duration(milliseconds: settings.value.commandTimeoutMs),
      () => _finish(record.id, CommandStatus.timedOut, 'No reply'),
    );
    if (!_raw(codec.encodeCommand(record.id, command))) {
      _finish(record.id, CommandStatus.failed, 'Could not send');
    } else if (log) {
      history.add(HistoryCategory.command, 'app', command.description,
          status: 'sent');
    }
    _notify();
    return record;
  }

  /// Press-and-hold driving: repeats while held so a lost release still ends
  /// in the controller's own timeout.
  bool startDrive(DriveDirection direction) {
    if (blockReason(direction) != null) return false;
    _drive?.cancel();
    _driving = direction;
    final command =
        RobotCommand.drive(direction, settings.value.speedPercent);
    send(command);
    _drive = Timer.periodic(
      Duration(milliseconds: settings.value.driveRepeatMs),
      (_) {
        if (blockReason(direction) != null) {
          stop();
        } else {
          send(command, log: false);
        }
      },
    );
    return true;
  }

  void endDrive() {
    if (_driving != null) stop();
  }

  /// Always allowed while connected. Returns false if it could not be sent.
  bool stop() {
    _drive?.cancel();
    _driving = null;
    final record = send(RobotCommand.stop);
    return record != null && record.status != CommandStatus.failed;
  }

  void _finish(String id, CommandStatus status, String? reason) {
    _timeouts.remove(id)?.cancel();
    final record = _records.where((r) => r.id == id).firstOrNull;
    if (record == null || record.status != CommandStatus.pending) return;
    record.status = status;
    record.reason = reason;
    if (status != CommandStatus.accepted) {
      history.add(HistoryCategory.command, 'controller',
          '${record.command.description}${reason == null ? '' : ': $reason'}',
          status: status.label);
      if (record.command.name == 'drive' && _driving != null) stop();
    }
    _notify();
  }

  bool _raw(String message) {
    try {
      _transport?.send(message);
      return _transport != null;
    } catch (_) {
      return false;
    }
  }

  String _nextId() =>
      'app-${DateTime.now().millisecondsSinceEpoch}-${_sequence++}';

  void _set(LinkStatus status, {String? error}) {
    _status = status;
    _error = error;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _url = null;
    _retry?.cancel();
    _close('App closed');
    super.dispose();
  }
}
