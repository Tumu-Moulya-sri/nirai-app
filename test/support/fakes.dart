import 'dart:async';
import 'dart:convert';

import 'package:nirai_mobile/services/robot_connection/robot_transport.dart';

class FakeTransport implements RobotTransport {
  final controller = StreamController<String>();
  final sent = <Map<String, Object?>>[];

  @override
  Stream<String> get incoming => controller.stream;

  @override
  void send(String message) =>
      sent.add(jsonDecode(message) as Map<String, Object?>);

  @override
  Future<void> close() async {}

  Iterable<Map<String, Object?>> get commands =>
      sent.where((m) => m['type'] == 'command');

  Future<void> receive(Map<String, Object?> message) async {
    controller.add(jsonEncode({'version': 1, ...message}));
    await Future<void>.delayed(Duration.zero);
  }

  Future<void> telemetry({
    String mode = 'manual',
    String obstacle = 'clear',
    bool emergencyStop = false,
  }) =>
      receive({
        'type': 'telemetry',
        'payload': {
          'mode': mode,
          'obstacle': obstacle,
          'emergency_stop': emergencyStop,
          'capabilities': ['drive', 'gripper'],
        },
      });
}
