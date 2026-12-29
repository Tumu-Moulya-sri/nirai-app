import 'package:material_ui/material_ui.dart';

import '../../app/app.dart';
import '../../core/status.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../services/camera/camera_service.dart';
import '../../services/inference/inference_service.dart';
import 'detection_painter.dart';

class CameraScreen extends StatelessWidget {
  const CameraScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([s.camera, s.inference, s.robot]),
      builder: (context, _) {
        final status = s.camera.status;
        final badge = cameraBadge(status);
        final analysed = s.inference.analysedFrame;
        // Boxes are only ever drawn on the frame they were computed from.
        final frame = analysed ?? s.camera.frame;
        final detections = s.inference.detections;
        final latency = s.inference.latency;
        final error = s.camera.error;
        final inferenceError = s.inference.error;
        final on = status != CameraStatus.disconnected;
        return AppPage(
          title: 'Camera & AI',
          subtitle: 'Live view and detections',
          actions: [StatusChip(label: badge.label, color: badge.color)],
          footer: StopBar(onStop: s.robot.stop),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: AspectRatio(
                aspectRatio:
                    frame == null ? 4 / 3 : frame.width / frame.height,
                child: ColoredBox(
                  color: AppColors.ink,
                  child: frame == null
                      ? const Center(
                          child: Text('No camera frame',
                              style: TextStyle(color: Colors.white70)),
                        )
                      : Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.memory(
                              frame.bytes,
                              fit: BoxFit.fill,
                              gaplessPlayback: true,
                              errorBuilder: (_, _, _) => const Center(
                                child: Text('Frame could not be decoded',
                                    style: TextStyle(color: Colors.white)),
                              ),
                            ),
                            if (analysed != null)
                              CustomPaint(
                                painter: DetectionPainter(
                                  detections: detections,
                                  imageSize: Size(analysed.width.toDouble(),
                                      analysed.height.toDouble()),
                                ),
                              ),
                          ],
                        ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (status == CameraStatus.stale)
              const NoticeBanner('Frames are stale. The picture is old.'),
            if (error != null) NoticeBanner(error, color: AppColors.red),
            if (s.inference.status == ModelStatus.unavailable)
              NoticeBanner('Detection paused. ${inferenceError ?? ''}')
            else if (inferenceError != null)
              NoticeBanner(inferenceError, color: AppColors.red),
            FilledButton.icon(
              onPressed: () => on ? s.camera.disconnect() : s.connectCamera(),
              icon: Icon(on ? Icons.videocam_off : Icons.videocam),
              label: Text(on ? 'Disconnect camera' : 'Connect camera'),
            ),
            const SizedBox(height: 12),
            SoftCard(
              child: Wrap(
                spacing: 24,
                runSpacing: 8,
                children: [
                  Text('Stream ${s.camera.fps.toStringAsFixed(1)} fps'),
                  Text('Frames ${s.camera.framesReceived}'),
                  Text('Dropped ${s.inference.droppedFrames}'),
                  Text(latency == null
                      ? 'Inference —'
                      : 'Inference ${latency.inMilliseconds} ms'),
                ],
              ),
            ),
            for (final d in detections)
              InfoTile(
                icon: d.className == 'weed' ? Icons.grass : Icons.eco_outlined,
                accent:
                    d.className == 'weed' ? AppColors.orange : AppColors.green,
                title: d.className,
                detail:
                    'Confidence ${(d.confidence * 100).toStringAsFixed(0)} %',
              ),
          ],
        );
      },
    );
  }
}
