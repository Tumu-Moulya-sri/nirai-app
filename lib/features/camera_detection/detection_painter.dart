import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../services/inference/detection.dart';

/// Draws boxes given in image pixels onto a view with the same aspect ratio.
/// Weeds use a thick box and a "!" tag, so colour is not the only cue.
class DetectionPainter extends CustomPainter {
  DetectionPainter({required this.detections, required this.imageSize});

  final List<Detection> detections;
  final Size imageSize;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / imageSize.width;
    final sy = size.height / imageSize.height;
    for (final d in detections) {
      final weed = d.className == 'weed';
      final color = weed ? AppColors.orange : AppColors.greenSoft;
      final box = Rect.fromLTRB(d.box.left * sx, d.box.top * sy,
          d.box.right * sx, d.box.bottom * sy);
      canvas.drawRRect(
        RRect.fromRectAndRadius(box, const Radius.circular(8)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = weed ? 4 : 2
          ..color = color,
      );
      final label = TextPainter(
        text: TextSpan(
          text: ' ${weed ? '! ' : ''}${d.className} '
              '${(d.confidence * 100).toStringAsFixed(0)}% ',
          style: TextStyle(
            color: AppColors.ink,
            backgroundColor: color,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: size.width);
      final maxX = (size.width - label.width).clamp(0.0, size.width);
      label.paint(
        canvas,
        Offset(box.left.clamp(0.0, maxX),
            (box.top - label.height).clamp(0.0, size.height)),
      );
      label.dispose();
    }
  }

  @override
  bool shouldRepaint(DetectionPainter old) =>
      old.detections != detections || old.imageSize != imageSize;
}
