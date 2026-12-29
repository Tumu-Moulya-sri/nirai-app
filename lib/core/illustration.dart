import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Decorative rover-in-a-field artwork drawn in code (no image assets).
class RoverArt extends StatelessWidget {
  const RoverArt({super.key, this.height = 150});

  final double height;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox(
          width: double.infinity,
          height: height,
          child: CustomPaint(painter: _RoverPainter()),
        ),
      );
}

class _RoverPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // Drawn on a 320 x 150 design grid, then scaled to fit.
    final scale =
        (size.width / 320) < (size.height / 150) ? size.width / 320 : size.height / 150;
    canvas.translate((size.width - 320 * scale) / 2, size.height - 150 * scale);
    canvas.scale(scale);

    Paint fill(Color c) => Paint()..color = c;
    void box(double x, double y, double w, double h, double r, Color c) =>
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
            fill(c));

    canvas.drawOval(
        const Rect.fromLTWH(20, 118, 280, 28), fill(Colors.white70));

    void plant(double x, double y, Color c) {
      for (final dx in [-10.0, 10.0]) {
        canvas.drawOval(
            Rect.fromCenter(
                center: Offset(x + dx, y - 6), width: 22, height: 12),
            fill(c));
      }
      canvas.drawOval(
          Rect.fromCenter(center: Offset(x, y - 16), width: 13, height: 24),
          fill(c));
    }

    plant(50, 130, AppColors.green);
    plant(82, 136, AppColors.greenSoft);
    plant(268, 132, AppColors.green);

    box(108, 72, 112, 42, 14, AppColors.yellow); // body
    box(122, 58, 56, 20, 8, Colors.white); // electronics deck
    box(192, 34, 8, 40, 4, AppColors.ink); // camera mast
    box(184, 22, 30, 20, 7, AppColors.orange); // camera
    canvas.drawCircle(const Offset(206, 32), 5, fill(Colors.white));

    final arm = Paint()
      ..color = AppColors.ink
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(
        Path()
          ..moveTo(212, 82)
          ..lineTo(244, 66)
          ..lineTo(258, 96),
        arm);
    canvas.drawPath(
        Path()
          ..moveTo(250, 108)
          ..lineTo(258, 96)
          ..lineTo(268, 106),
        arm..strokeWidth = 4);

    for (final x in [128.0, 200.0]) {
      canvas.drawCircle(Offset(x, 118), 19, fill(AppColors.ink));
      canvas.drawCircle(Offset(x, 118), 8, fill(Colors.white));
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
