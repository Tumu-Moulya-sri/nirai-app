import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../core/status.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../services/robot_connection/robot_protocol.dart';
import '../dashboard/dashboard_screen.dart';

class ManualScreen extends StatelessWidget {
  const ManualScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([s.robot, s.settings]),
      builder: (context, _) {
        final robot = s.robot;
        final live = robot.liveTelemetry;
        final badge = linkBadge(robot.status);
        final block = robot.blockReason();
        final forwardBlock = robot.blockReason(DriveDirection.forward);
        final speed = s.settings.value.speedPercent;
        final gripper = live != null &&
            live.emergencyStop == false &&
            live.mode == 'manual' &&
            live.capabilities.contains('gripper');
        final latest = robot.commands.firstOrNull;

        Widget pad(DriveDirection d, IconData icon, String label) => HoldButton(
              icon: icon,
              label: label,
              enabled: robot.blockReason(d) == null,
              onStart: () => robot.startDrive(d),
              onEnd: robot.endDrive,
            );

        return AppPage(
          title: 'Manual control',
          subtitle: 'Press and hold to move, release to stop',
          actions: [StatusChip(label: badge.label, color: badge.color)],
          footer: StopBar(onStop: robot.stop),
          children: [
            if (live?.simulated ?? false)
              const NoticeBanner('SIMULATED controller: nothing moves.'),
            if (block != null)
              NoticeBanner(block)
            else if (forwardBlock != null)
              NoticeBanner('Forward blocked: $forwardBlock'),
            if (robot.connected && live != null && live.mode != 'manual')
              OutlinedButton(
                onPressed: () =>
                    _confirmMode(context, () => robot.send(RobotCommand.mode('manual'))),
                child: const Text('Switch to manual mode'),
              ),
            SoftCard(
              // Keeps a held button alive when banners above come and go.
              key: const ValueKey('drive-pad'),
              child: Column(
                children: [
                  pad(DriveDirection.forward, Icons.arrow_upward, 'Forward'),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      pad(DriveDirection.left, Icons.turn_left, 'Left'),
                      pad(DriveDirection.right, Icons.turn_right, 'Right'),
                    ],
                  ),
                  const SizedBox(height: 10),
                  pad(DriveDirection.backward, Icons.arrow_downward, 'Back'),
                ],
              ),
            ),
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Speed $speed %',
                      style: Theme.of(context).textTheme.titleMedium),
                  Slider(
                    value: speed.toDouble(),
                    max: 100,
                    divisions: 20,
                    label: '$speed %',
                    onChanged: (v) {
                      robot.endDrive();
                      unawaited(s.settings.update(
                          s.settings.value.copyWith(speedPercent: v.round())));
                    },
                  ),
                ],
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: gripper
                        ? () => robot.send(RobotCommand.gripper(open: true))
                        : null,
                    child: const Text('Open gripper'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                    onPressed: gripper
                        ? () => robot.send(RobotCommand.gripper(open: false))
                        : null,
                    child: const Text('Close gripper'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (latest != null) CommandTile(record: latest),
            const NoticeBanner(
              'The STOP button is software only. Keep the physical emergency '
              'stop within reach.',
              color: AppColors.red,
            ),
          ],
        );
      },
    );
  }

  Future<void> _confirmMode(BuildContext context, VoidCallback onYes) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Switch to manual mode?'),
        content: const Text('Any autonomous activity will be interrupted.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Switch')),
        ],
      ),
    );
    if (ok ?? false) onYes();
  }
}

/// Uses raw pointer events so release and cancel are always seen.
class HoldButton extends StatefulWidget {
  const HoldButton({
    super.key,
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onStart,
    required this.onEnd,
  });

  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback onStart;
  final VoidCallback onEnd;

  @override
  State<HoldButton> createState() => _HoldButtonState();
}

class _HoldButtonState extends State<HoldButton> {
  int? _pointer;

  void _release(PointerEvent event) {
    if (event.pointer != _pointer) return;
    setState(() => _pointer = null);
    widget.onEnd();
  }

  @override
  void deactivate() {
    if (_pointer != null) {
      _pointer = null;
      // Deferred: notifying listeners while the tree unmounts is an error.
      scheduleMicrotask(widget.onEnd);
    }
    super.deactivate();
  }

  @override
  Widget build(BuildContext context) {
    final pressed = _pointer != null && widget.enabled;
    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: widget.label,
      child: Listener(
        onPointerDown: (event) {
          if (!widget.enabled || _pointer != null) return;
          setState(() => _pointer = event.pointer);
          widget.onStart();
        },
        onPointerUp: _release,
        onPointerCancel: _release,
        onPointerMove: (event) {
          // Sliding off the button also stops.
          final size = context.size;
          if (event.pointer == _pointer &&
              size != null &&
              !(Offset.zero & size).contains(event.localPosition)) {
            _release(event);
          }
        },
        // Claims drags so holding a button never scrolls the page.
        child: GestureDetector(
          onVerticalDragUpdate: (_) {},
          onHorizontalDragUpdate: (_) {},
          child: Container(
            width: 112,
            height: 80,
            decoration: BoxDecoration(
              color: !widget.enabled
                  ? const Color(0xFFE6EAE4)
                  : pressed
                      ? AppColors.orange
                      : AppColors.yellow,
              borderRadius: BorderRadius.circular(26),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(widget.icon,
                    size: 30,
                    color: widget.enabled ? AppColors.ink : AppColors.muted),
                Text(widget.label,
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color:
                            widget.enabled ? AppColors.ink : AppColors.muted)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
