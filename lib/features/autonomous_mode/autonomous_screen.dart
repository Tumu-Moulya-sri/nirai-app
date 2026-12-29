import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../core/status.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../services/robot_connection/robot_protocol.dart';

class AutonomousScreen extends StatelessWidget {
  const AutonomousScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([s.robot, s.inference]),
      builder: (context, _) {
        final live = s.robot.liveTelemetry;
        final badge = linkBadge(s.robot.status);
        final supported =
            live != null && live.capabilities.contains('autonomous');
        final canStart = live != null &&
            supported &&
            live.emergencyStop == false &&
            live.obstacle == ObstacleState.clear;
        final advice = s.navigation.evaluate(s.inference.detections, live);
        final weeds = s.inference.detections
            .where((d) => d.className == 'weed')
            .length;
        final state = live?.autoState ?? AutoState.unknown;
        return AppPage(
          title: 'Autonomous',
          subtitle: 'State reported by the controller',
          actions: [StatusChip(label: badge.label, color: badge.color)],
          footer: StopBar(onStop: s.robot.stop),
          children: [
            if (live?.simulated ?? false)
              const NoticeBanner('SIMULATED controller: nothing moves.'),
            SoftCard(
              color: AppColors.greenSoft,
              padding: const EdgeInsets.all(24),
              child: SizedBox(
                width: double.infinity,
                child: Column(
                  children: [
                    const Icon(Icons.route_outlined, size: 44),
                    const SizedBox(height: 8),
                    Text(state.label,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineMedium),
                  ],
                ),
              ),
            ),
            InfoTile(
              icon: Icons.grass,
              accent: AppColors.orange,
              title: 'AI weed candidates: $weeds',
              detail: 'Fresh detections above the threshold',
            ),
            InfoTile(
              icon: Icons.rule,
              title: advice.summary,
              detail: advice.reason,
            ),
            if (!supported)
              const NoticeBanner(
                  'The controller does not report autonomous support.')
            else if (!canStart)
              const NoticeBanner(
                  'Start needs a clear path and no emergency stop.'),
            FilledButton.icon(
              onPressed: canStart ? () => _start(context) : null,
              icon: const Icon(Icons.play_arrow),
              label: const Text('Start'),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: supported
                        ? () => s.robot.send(RobotCommand.autonomous('pause'))
                        : null,
                    child: const Text('Pause'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                    onPressed: supported
                        ? () => s.robot.send(RobotCommand.autonomous('stop'))
                        : null,
                    child: const Text('End run'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: s.robot.connected
                  ? () {
                      if (live?.emergencyStop == true) {
                        _reset(context);
                      } else {
                        s.robot.send(RobotCommand.emergencyStop);
                      }
                    }
                  : null,
              style: OutlinedButton.styleFrom(foregroundColor: AppColors.red),
              child: Text(live?.emergencyStop == true
                  ? 'Reset software emergency stop'
                  : 'Software emergency stop'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _start(BuildContext context) async {
    final robot = AppScope.of(context).robot;
    if (await _confirm(context, 'Start autonomous mode?',
        'The rover may move on its own. Clear the area first.')) {
      robot.send(RobotCommand.autonomous('start'));
    }
  }

  Future<void> _reset(BuildContext context) async {
    final robot = AppScope.of(context).robot;
    if (await _confirm(context, 'Reset emergency stop?',
        'Only reset after checking the rover and its surroundings.')) {
      robot.send(RobotCommand.resetEmergencyStop);
    }
  }

  Future<bool> _confirm(
      BuildContext context, String title, String message) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Confirm')),
        ],
      ),
    );
    return ok ?? false;
  }
}
