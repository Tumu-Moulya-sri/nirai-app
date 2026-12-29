import 'package:flutter_test/flutter_test.dart';
import 'package:nirai_mobile/services/robot_connection/robot_protocol.dart';
import 'package:nirai_mobile/services/robot_connection/robot_service.dart';
import 'package:nirai_mobile/services/storage/history_store.dart';
import 'package:nirai_mobile/services/storage/settings_store.dart';

import 'support/fakes.dart';

void main() {
  late SettingsStore settings;
  late FakeTransport link;
  late RobotService robot;

  Future<void> wait(int ms) => Future<void>.delayed(Duration(milliseconds: ms));

  setUp(() async {
    settings = SettingsStore(null);
    await settings.update(const AppSettings(
        commandTimeoutMs: 200, telemetryStaleMs: 300, driveRepeatMs: 50));
    robot = RobotService(
      settings: settings,
      history: HistoryStore(null),
      connector: (_) async => link = FakeTransport(),
    );
    await robot.connect('ws://test.local');
  });

  tearDown(() => robot.dispose());

  test('codec never throws on bad input', () {
    const codec = RobotCodec();
    for (final bad in ['', '[1]', '{', '{"version":1,"type":"nope"}']) {
      expect(codec.decode(bad), isA<InvalidMessage>());
    }
    final other = codec.decode('{"version":2}') as InvalidMessage;
    expect(other.versionMismatch, isTrue);
  });

  test('movement needs fresh telemetry', () async {
    expect(robot.startDrive(DriveDirection.forward), isFalse);
    await link.telemetry();
    expect(robot.startDrive(DriveDirection.forward), isTrue);
    robot.endDrive();
    await wait(400);
    expect(robot.blockReason(), 'No fresh telemetry from controller');
  });

  test('unknown obstacle blocks forward but not reverse', () async {
    await link.telemetry(obstacle: 'unknown');
    expect(robot.blockReason(DriveDirection.forward), isNotNull);
    expect(robot.blockReason(DriveDirection.backward), isNull);
  });

  test('release sends stop', () async {
    await link.telemetry();
    robot.startDrive(DriveDirection.left);
    robot.endDrive();
    expect(link.commands.last['name'], 'stop');
    expect(robot.driving, isNull);
  });

  test('tracks accepted, rejected and timed out', () async {
    robot.send(RobotCommand.gripper(open: true));
    final first = robot.commands.first;
    await link.receive(
        {'type': 'ack', 'message_id': first.id, 'status': 'accepted'});
    expect(first.status, CommandStatus.accepted);

    robot.send(RobotCommand.gripper(open: false));
    final second = robot.commands.first;
    await link.receive({
      'type': 'ack',
      'message_id': second.id,
      'status': 'rejected',
      'reason': 'busy',
    });
    expect(second.status, CommandStatus.rejected);

    robot.send(RobotCommand.stop);
    final third = robot.commands.first;
    await wait(300);
    expect(third.status, CommandStatus.timedOut);
  });

  test('nothing is replayed after reconnect', () async {
    await link.telemetry();
    robot.startDrive(DriveDirection.backward);
    final old = link;
    await old.controller.close();
    await wait(1300); // first retry is after 1 s
    expect(identical(old, link), isFalse);
    expect(link.commands, isEmpty);
    expect(robot.driving, isNull);
  });
}
