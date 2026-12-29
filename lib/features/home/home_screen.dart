import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../core/illustration.dart';
import '../../core/status.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../services/camera/camera_service.dart';
import '../../services/inference/inference_service.dart';
import '../../services/robot_connection/robot_service.dart';
import '../dashboard/dashboard_screen.dart';
import '../settings/settings_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onOpenTab});

  final ValueChanged<int> onOpenTab;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([s.camera, s.robot, s.inference]),
      builder: (context, _) {
        final cameraOn = s.camera.status != CameraStatus.disconnected;
        final robotOn = s.robot.status != LinkStatus.disconnected;
        final camera = cameraBadge(s.camera.status);
        final link = linkBadge(s.robot.status);
        final modelReady = s.inference.status == ModelStatus.ready;
        return AppPage(
          title: 'NIRAI',
          subtitle: 'Precision weed extraction rover',
          actions: [
            RoundIconButton(
              icon: Icons.settings_outlined,
              tooltip: 'Settings',
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const SettingsScreen())),
            ),
          ],
          children: [
            const SoftCard(color: AppColors.greenSoft, child: RoverArt()),
            InfoTile(
              icon: Icons.videocam_outlined,
              title: 'Camera',
              detail: s.camera.error ??
                  (cameraOn ? 'ESP32-CAM stream' : 'Tap Connect to start'),
              accent: AppColors.orange,
              trailing: _ConnectColumn(
                chip: StatusChip(label: camera.label, color: camera.color),
                connected: cameraOn,
                onPressed: () =>
                    cameraOn ? s.camera.disconnect() : s.connectCamera(),
              ),
            ),
            InfoTile(
              icon: Icons.memory,
              title: 'Controller',
              detail: s.robot.error ??
                  (robotOn ? 'Main ESP32 link' : 'Tap Connect to start'),
              trailing: _ConnectColumn(
                chip: StatusChip(label: link.label, color: link.color),
                connected: robotOn,
                onPressed: () =>
                    robotOn ? s.robot.disconnect() : s.connectRobot(),
              ),
            ),
            InfoTile(
              icon: Icons.center_focus_strong,
              title: 'AI model',
              detail: modelReady
                  ? 'Version ${s.inference.detector.modelVersion}'
                  : s.inference.error ?? 'Loading model',
              accent: modelReady ? AppColors.green : AppColors.muted,
            ),
            const SizedBox(height: 4),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const DashboardScreen())),
              icon: const Icon(Icons.dashboard_outlined),
              label: const Text('Open dashboard'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => onOpenTab(1),
              icon: const Icon(Icons.videocam_outlined),
              label: const Text('View live camera'),
            ),
          ],
        );
      },
    );
  }
}

class _ConnectColumn extends StatelessWidget {
  const _ConnectColumn({
    required this.chip,
    required this.connected,
    required this.onPressed,
  });

  final Widget chip;
  final bool connected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          chip,
          TextButton(
            onPressed: onPressed,
            child: Text(connected ? 'Disconnect' : 'Connect'),
          ),
        ],
      );
}
