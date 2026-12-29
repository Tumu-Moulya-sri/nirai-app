import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../core/status.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../services/robot_connection/robot_protocol.dart';
import '../../services/robot_connection/robot_service.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return ListenableBuilder(
      listenable: s.robot,
      builder: (context, _) {
        final last = s.robot.telemetry;
        final live = s.robot.liveTelemetry;
        final badge = linkBadge(s.robot.status);
        final distance = live?.obstacleDistanceCm;
        final battery = live?.batteryPercent;
        final obstacle = live?.obstacle ?? ObstacleState.unknown;
        return AppPage(
          title: 'Dashboard',
          subtitle: last == null
              ? 'No telemetry received'
              : 'Last update ${clockText(last.receivedAt)}'
                  '${live == null ? ' (stale)' : ''}',
          actions: [StatusChip(label: badge.label, color: badge.color)],
          footer: StopBar(onStop: s.robot.stop),
          children: [
            if (live?.simulated ?? false)
              const NoticeBanner('SIMULATED data: not a real rover.'),
            if (s.robot.protocolWarning != null)
              NoticeBanner('Ignored a message: ${s.robot.protocolWarning}'),
            _ObstacleDial(obstacle: obstacle),
            Row(
              children: [
                Expanded(
                    child: _Metric('Robot state', live?.state ?? 'Unknown')),
                const SizedBox(width: 12),
                Expanded(child: _Metric('Mode', live?.mode ?? 'Unknown')),
              ],
            ),
            Row(
              children: [
                Expanded(
                    child: _Metric('Distance',
                        distance == null ? '—' : '${distance.round()} cm')),
                const SizedBox(width: 12),
                Expanded(
                    child: _Metric('Battery',
                        battery == null ? '—' : '${battery.round()} %')),
              ],
            ),
            Text('Recent commands',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            if (s.robot.commands.isEmpty)
              const SoftCard(child: Text('No commands sent yet.')),
            for (final record in s.robot.commands.take(8))
              CommandTile(record: record),
          ],
        );
      },
    );
  }
}

class CommandTile extends StatelessWidget {
  const CommandTile({super.key, required this.record});

  final CommandRecord record;

  @override
  Widget build(BuildContext context) {
    final color = switch (record.status) {
      CommandStatus.accepted => AppColors.green,
      CommandStatus.pending => AppColors.orange,
      _ => AppColors.red,
    };
    final reason = record.reason;
    return InfoTile(
      icon: Icons.send_outlined,
      accent: color,
      title: record.command.description,
      detail: '${clockText(record.sentAt)}'
          '${reason == null ? '' : ' · $reason'}',
      trailing: StatusChip(label: record.status.label, color: color),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => SoftCard(
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 4),
              Text(value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge),
            ],
          ),
        ),
      );
}

/// Round status view in the spirit of the reference map. It is not a map:
/// the project has no localization.
class _ObstacleDial extends StatelessWidget {
  const _ObstacleDial({required this.obstacle});

  final ObstacleState obstacle;

  @override
  Widget build(BuildContext context) {
    final (color, label, icon) = switch (obstacle) {
      ObstacleState.clear => (
          AppColors.green,
          'Path reported clear',
          Icons.check_circle_outline
        ),
      ObstacleState.detected => (
          AppColors.red,
          'Obstacle detected',
          Icons.warning_amber
        ),
      ObstacleState.unknown => (
          AppColors.muted,
          'Obstacle status unknown',
          Icons.help_outline
        ),
    };
    return Center(
      child: Container(
        width: 220,
        height: 220,
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white,
          border: Border.all(color: color.withValues(alpha: 0.35), width: 14),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 52, color: color),
            const SizedBox(height: 8),
            Text(label,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium),
          ],
        ),
      ),
    );
  }
}
