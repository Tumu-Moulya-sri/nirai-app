import 'dart:convert';

import 'package:flutter/foundation.dart';

/// PROVISIONAL. Person 4 owns the real protocol. Only the envelope (version,
/// message_id, type, name, payload) appears in the project documents, and even
/// that is marked illustrative. Every other name here is a placeholder. All
/// wire names live in this file and tools/mock_rig.py, so change them there.
const int protocolVersion = 1;

enum DriveDirection { forward, backward, left, right }

enum ObstacleState { clear, detected, unknown }

/// Autonomous states listed in the Person 2 guide.
enum AutoState {
  unknown('Unknown'),
  scanning('Scanning'),
  candidateFound('Candidate found'),
  targetRejected('Target rejected'),
  waitingForPositioning('Waiting for safe positioning'),
  approachRequested('Approach requested'),
  extractionAttempted('Extraction attempted (unverified)'),
  stopped('Stopped'),
  error('Error');

  const AutoState(this.label);
  final String label;
}

@immutable
class RobotCommand {
  const RobotCommand._(this.name, [this.payload = const {}]);

  final String name;
  final Map<String, Object?> payload;

  static const stop = RobotCommand._('stop');
  static const emergencyStop = RobotCommand._('emergency_stop');
  static const resetEmergencyStop = RobotCommand._('reset_emergency_stop');

  static RobotCommand drive(DriveDirection direction, int speedPercent) =>
      RobotCommand._('drive', {
        'direction': direction.name,
        'speed_percent': speedPercent.clamp(0, 100),
      });

  static RobotCommand gripper({required bool open}) =>
      RobotCommand._('gripper', {'action': open ? 'open' : 'close'});

  static RobotCommand mode(String mode) =>
      RobotCommand._('set_mode', {'mode': mode});

  static RobotCommand autonomous(String action) =>
      RobotCommand._('autonomous', {'action': action});

  String get description => payload.isEmpty
      ? name
      : '$name ${payload.values.join(' ')}';
}

/// Controller status. A field the controller did not send stays null/unknown.
@immutable
class Telemetry {
  const Telemetry({
    required this.receivedAt,
    this.state,
    this.mode,
    this.obstacle = ObstacleState.unknown,
    this.obstacleDistanceCm,
    this.batteryPercent,
    this.emergencyStop,
    this.autoState = AutoState.unknown,
    this.capabilities = const {},
    this.simulated = false,
  });

  final DateTime receivedAt;
  final String? state;
  final String? mode;
  final ObstacleState obstacle;
  final double? obstacleDistanceCm;
  final double? batteryPercent;
  final bool? emergencyStop;
  final AutoState autoState;
  final Set<String> capabilities;

  /// True when a simulator says it is one. Shown prominently in the UI.
  final bool simulated;
}

sealed class RobotMessage {
  const RobotMessage();
}

class AckMessage extends RobotMessage {
  const AckMessage(this.messageId, {required this.accepted, this.reason});
  final String messageId;
  final bool accepted;
  final String? reason;
}

class TelemetryMessage extends RobotMessage {
  const TelemetryMessage(this.telemetry);
  final Telemetry telemetry;
}

class InvalidMessage extends RobotMessage {
  const InvalidMessage(this.reason, {this.versionMismatch = false});
  final String reason;
  final bool versionMismatch;
}

class RobotCodec {
  const RobotCodec();

  String encodeCommand(String messageId, RobotCommand command) => jsonEncode({
        'version': protocolVersion,
        'message_id': messageId,
        'type': 'command',
        'name': command.name,
        'payload': command.payload,
      });

  String encodeHeartbeat(String messageId) => jsonEncode({
        'version': protocolVersion,
        'message_id': messageId,
        'type': 'heartbeat',
      });

  /// Never throws.
  RobotMessage decode(String text) {
    if (text.length > 8192) return const InvalidMessage('message too large');
    final Object? data;
    try {
      data = jsonDecode(text);
    } on FormatException {
      return const InvalidMessage('not JSON');
    }
    if (data is! Map<String, Object?>) {
      return const InvalidMessage('not an object');
    }
    if (data['version'] != protocolVersion) {
      return InvalidMessage('unsupported version ${data['version']}',
          versionMismatch: true);
    }
    switch (data['type']) {
      case 'ack':
        final id = data['message_id'];
        final status = data['status'];
        final reason = data['reason'];
        if (id is! String ||
            (status != 'accepted' && status != 'rejected')) {
          return const InvalidMessage('bad ack');
        }
        return AckMessage(id,
            accepted: status == 'accepted',
            reason: reason is String ? reason : null);
      case 'telemetry':
        final p = data['payload'];
        if (p is! Map<String, Object?>) {
          return const InvalidMessage('bad telemetry');
        }
        return TelemetryMessage(_telemetry(p));
      default:
        return InvalidMessage('unknown type ${data['type']}');
    }
  }

  Telemetry _telemetry(Map<String, Object?> p) {
    String? text(String key) {
      final v = p[key];
      return v is String ? v : null;
    }

    double? number(String key, double max) {
      final v = p[key];
      return v is num && v >= 0 && v <= max ? v.toDouble() : null;
    }

    final eStop = p['emergency_stop'];
    final caps = p['capabilities'];
    return Telemetry(
      receivedAt: DateTime.now(),
      state: text('state'),
      mode: text('mode'),
      obstacle: switch (p['obstacle']) {
        'clear' => ObstacleState.clear,
        'detected' => ObstacleState.detected,
        _ => ObstacleState.unknown,
      },
      obstacleDistanceCm: number('obstacle_distance_cm', 10000),
      batteryPercent: number('battery_percent', 100),
      emergencyStop: eStop is bool ? eStop : null,
      autoState: AutoState.values
              .where((s) => s.name == p['auto_state'])
              .firstOrNull ??
          AutoState.unknown,
      capabilities: caps is List ? caps.whereType<String>().toSet() : const {},
      simulated: p['simulated'] == true,
    );
  }
}
